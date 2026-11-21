import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../"
import "../reusables"

Item {
    id: dlgRoot
    required property var panel
    property string activeDialog: "" // "", "wifi", "bluetooth", "audioOutput", "audioInput", "nightLight", "power"

    visible: activeDialog !== ""
    anchors.fill: parent
    z: 100

    property string pskTargetSsid: ""
    property bool isScanningWifi: false

    readonly property var wifiDevice: {
        let devs = Networking.devices ? Networking.devices.values : null;
        if (!devs) return null;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    readonly property var sortedWifiNetworks: {
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return [];
        let arr = [];
        let seen = {};
        let raw = wifiDevice.networks.values;
        for (let i = 0; i < raw.length; i++) {
            let n = raw[i];
            if (!n || !n.name || n.name === "") continue;
            if (!seen[n.name] || n.connected || n.signalStrength > seen[n.name].signalStrength) {
                seen[n.name] = n;
            }
        }
        for (let k in seen) arr.push(seen[k]);
        arr.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            return (b.signalStrength || 0) - (a.signalStrength || 0);
        });
        return arr;
    }

    readonly property var sortedBtDevices: {
        let adapter = Bluetooth.defaultAdapter;
        if (!adapter || !adapter.devices) return [];
        let vals = adapter.devices.values || adapter.devices;
        let arr = [];
        let count = vals.length !== undefined ? vals.length : (vals.count || 0);
        for (let i = 0; i < count; i++) {
            let d = vals[i] !== undefined ? vals[i] : (vals.get ? vals.get(i) : null);
            if (d && (d.name || d.address)) arr.push(d);
        }
        arr.sort(function(a, b) {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            return (a.name || a.address).localeCompare(b.name || b.address);
        });
        return arr;
    }

    onActiveDialogChanged: {
        pskTargetSsid = "";
        pskInput.text = "";
        if (activeDialog === "wifi") {
            if (wifiDevice) wifiDevice.scannerEnabled = true;
        } else if (wifiDevice) {
            wifiDevice.scannerEnabled = false;
        }
        if (activeDialog === "bluetooth") {
            if (Bluetooth.defaultAdapter) {
                Bluetooth.defaultAdapter.enabled = true;
                Bluetooth.defaultAdapter.discovering = true;
            }
        } else if (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.discovering) {
            Bluetooth.defaultAdapter.discovering = false;
        }
        if (activeDialog === "nightLight") {
            nightTempSlider.value = Gamma.getSavedTemperature("");
        }
    }

    function close() {
        activeDialog = "";
    }

    // Dimmed backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.crust, 0.72)
        radius: panel.s(28)

        MouseArea {
            anchors.fill: parent
            onClicked: dlgRoot.close()
        }
    }

    // Dialog surface card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: parent.width - panel.s(24)
        height: Math.min(parent.height - panel.s(40), dlgCol.implicitHeight + panel.s(28))
        radius: panel.boxRadius
        color: ThemeBackend.base
        border.width: 1
        border.color: ThemeBackend.surface2

        // Swallow clicks inside the card
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: dlgCol
            anchors.fill: parent
            anchors.margins: panel.s(14)
            spacing: panel.s(10)

            // Dialog Title Header
            RowLayout {
                Layout.fillWidth: true
                spacing: panel.s(8)

                Text {
                    text: {
                        switch (dlgRoot.activeDialog) {
                            case "wifi": return "󰤨";
                            case "bluetooth": return "󰂯";
                            case "audioOutput": return "󰕾";
                            case "audioInput": return "󰍬";
                            case "nightLight": return "󰖔";
                            case "power": return "󰐥";
                            case "more": return "󰇘";
                            default: return "";
                        }
                    }
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: panel.s(18)
                    color: ThemeBackend.blue
                }

                Text {
                    Layout.fillWidth: true
                    text: {
                        switch (dlgRoot.activeDialog) {
                            case "wifi": return "Wi-Fi Networks";
                            case "bluetooth": return "Bluetooth Devices";
                            case "audioOutput": return "Audio Output & Mixer";
                            case "audioInput": return "Microphone & Input";
                            case "nightLight": return "Night Light";
                            case "power": return "Session & Power";
                            case "more": return "Quick Menu";
                            default: return "";
                        }
                    }
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: panel.s(14)
                    color: ThemeBackend.text
                }

                // Refresh/Scan button for Wi-Fi or Bluetooth
                IconButton {
                    visible: dlgRoot.activeDialog === "wifi" || dlgRoot.activeDialog === "bluetooth"
                    size: panel.s(28)
                    cornerRadius: panel.s(14)
                    buttonIcon: "󰑓"
                    iconFontSize: panel.s(14)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: {
                        if (dlgRoot.activeDialog === "wifi" && dlgRoot.wifiDevice) {
                            dlgRoot.wifiDevice.scannerEnabled = false;
                            dlgRoot.wifiDevice.scannerEnabled = true;
                        } else if (dlgRoot.activeDialog === "bluetooth" && Bluetooth.defaultAdapter) {
                            Bluetooth.defaultAdapter.discovering = !Bluetooth.defaultAdapter.discovering;
                        }
                    }
                }

                // Close button
                IconButton {
                    size: panel.s(28)
                    cornerRadius: panel.s(14)
                    buttonIcon: "󰅖"
                    iconFontSize: panel.s(14)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: dlgRoot.close()
                }
            }

            // 1. WI-FI NETWORKS
            ColumnLayout {
                visible: dlgRoot.activeDialog === "wifi"
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? panel.s(360) : 0
                spacing: panel.s(8)

                // Password prompt when selecting a protected network
                RowLayout {
                    visible: dlgRoot.pskTargetSsid !== ""
                    Layout.fillWidth: true
                    spacing: panel.s(6)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: panel.s(34)
                        radius: panel.s(8)
                        color: ThemeBackend.surface1
                        border.width: 1
                        border.color: ThemeBackend.blue

                        TextInput {
                            id: pskInput
                            anchors.fill: parent
                            anchors.leftMargin: panel.s(10)
                            anchors.rightMargin: panel.s(10)
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: panel.s(11)
                            color: ThemeBackend.text
                            onAccepted: {
                                let nets = dlgRoot.sortedWifiNetworks;
                                for (let i = 0; i < nets.length; i++) {
                                    if (nets[i].name === dlgRoot.pskTargetSsid) {
                                        nets[i].connectWithPsk(text);
                                        break;
                                    }
                                }
                                dlgRoot.pskTargetSsid = "";
                                text = "";
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Password for " + dlgRoot.pskTargetSsid
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: panel.s(11)
                                color: ThemeBackend.overlay0
                                visible: !pskInput.text
                            }
                        }
                    }

                    ClickButton {
                        Layout.preferredWidth: panel.s(72)
                        Layout.preferredHeight: panel.s(34)
                        cornerRadius: panel.s(8)
                        buttonText: "Join"
                        textFontSize: panel.s(11)
                        accentColor: ThemeBackend.blue
                        textColor: ThemeBackend.crust
                        onTriggered: pskInput.accepted()
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: panel.s(5)
                    model: dlgRoot.sortedWifiNetworks
                    boundsBehavior: Flickable.StopAtBounds

                    Text {
                        anchors.centerIn: parent
                        visible: dlgRoot.sortedWifiNetworks.length === 0
                        text: Networking.wifiEnabled ? "Scanning for Wi-Fi..." : "Wi-Fi is turned off"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(12)
                        color: ThemeBackend.overlay0
                    }

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: panel.s(42)
                        radius: panel.s(10)
                        color: modelData.connected ? Qt.alpha(ThemeBackend.blue, 0.22)
                            : (wifiMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                        border.width: modelData.connected ? 1 : 0
                        border.color: ThemeBackend.blue

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: panel.s(10)
                            anchors.rightMargin: panel.s(10)
                            spacing: panel.s(10)

                            Text {
                                text: modelData.signalStrength > 0.7 ? "󰤨" : (modelData.signalStrength > 0.4 ? "󰤥" : "󰤢")
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: panel.s(16)
                                color: modelData.connected ? ThemeBackend.blue : ThemeBackend.subtext0
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: modelData.connected ? Font.Bold : Font.Medium
                                    font.pixelSize: panel.s(12)
                                    color: ThemeBackend.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: modelData.connected ? "Connected" : (Math.round((modelData.signalStrength || 0) * 100) + "%")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: panel.s(9)
                                    color: modelData.connected ? ThemeBackend.blue : ThemeBackend.subtext0
                                }
                            }

                            Text {
                                visible: modelData.security !== undefined && modelData.security !== WifiSecurityType.Open
                                text: "󰌾"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: panel.s(12)
                                color: ThemeBackend.overlay1
                            }
                        }

                        MouseArea {
                            id: wifiMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.connected) {
                                    modelData.disconnect();
                                } else {
                                    modelData.connect();
                                    if (modelData.security !== undefined && modelData.security !== WifiSecurityType.Open && !modelData.known) {
                                        dlgRoot.pskTargetSsid = modelData.name;
                                        pskInput.forceActiveFocus();
                                    }
                                }
                            }
                            onPressAndHold: {
                                dlgRoot.pskTargetSsid = modelData.name;
                                pskInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // 2. BLUETOOTH DEVICES
            ColumnLayout {
                visible: dlgRoot.activeDialog === "bluetooth"
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? panel.s(360) : 0
                spacing: panel.s(8)

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: panel.s(5)
                    model: dlgRoot.sortedBtDevices
                    boundsBehavior: Flickable.StopAtBounds

                    Text {
                        anchors.centerIn: parent
                        visible: dlgRoot.sortedBtDevices.length === 0
                        text: Bluetooth.defaultAdapter ? "Scanning for Bluetooth devices..." : "No Bluetooth adapter found"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(12)
                        color: ThemeBackend.overlay0
                    }

                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: panel.s(44)
                        radius: panel.s(10)
                        color: modelData.connected ? Qt.alpha(ThemeBackend.blue, 0.22)
                            : (btMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                        border.width: modelData.connected ? 1 : 0
                        border.color: ThemeBackend.blue

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: panel.s(10)
                            anchors.rightMargin: panel.s(10)
                            spacing: panel.s(10)

                            Text {
                                text: modelData.connected ? "󰂱" : "󰂯"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: panel.s(16)
                                color: modelData.connected ? ThemeBackend.blue : ThemeBackend.subtext0
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name || modelData.address
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: modelData.connected ? Font.Bold : Font.Medium
                                    font.pixelSize: panel.s(12)
                                    color: ThemeBackend.text
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: modelData.connected ? ("Connected" + (modelData.batteryAvailable ? (" · " + Math.round(modelData.battery * 100) + "%") : ""))
                                        : (modelData.paired ? "Paired" : modelData.address)
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: panel.s(9)
                                    color: modelData.connected ? ThemeBackend.blue : ThemeBackend.subtext0
                                }
                            }
                        }

                        MouseArea {
                            id: btMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.connected) {
                                    modelData.disconnect();
                                } else {
                                    modelData.trusted = true;
                                    if (!modelData.paired && !modelData.bonded) modelData.pair();
                                    else modelData.connect();
                                }
                            }
                        }
                    }
                }
            }

            // 3. AUDIO OUTPUT & INPUT SWITCHER + APP MIXER
            ColumnLayout {
                visible: dlgRoot.activeDialog === "audioOutput" || dlgRoot.activeDialog === "audioInput"
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? panel.s(320) : 0
                spacing: panel.s(8)

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: audioListCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: audioListCol
                        width: parent.width
                        spacing: panel.s(6)

                        Text {
                            text: dlgRoot.activeDialog === "audioOutput" ? "Output Devices" : "Input Devices"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(11)
                            color: ThemeBackend.subtext0
                        }

                        Repeater {
                            model: dlgRoot.activeDialog === "audioOutput" ? Audio.outputs : Audio.inputs
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isDefault: dlgRoot.activeDialog === "audioOutput"
                                    ? (Audio.defaultSink && modelData.id === Audio.defaultSink.id)
                                    : (Audio.defaultSource && modelData.id === Audio.defaultSource.id)
                                Layout.fillWidth: true
                                Layout.preferredHeight: panel.s(38)
                                radius: panel.s(10)
                                color: isDefault ? Qt.alpha(ThemeBackend.blue, 0.22)
                                    : (devMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                                border.width: isDefault ? 1 : 0
                                border.color: ThemeBackend.blue

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: panel.s(10)
                                    anchors.rightMargin: panel.s(10)
                                    spacing: panel.s(8)

                                    Text {
                                        text: dlgRoot.activeDialog === "audioOutput" ? "󰕾" : "󰍬"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: panel.s(15)
                                        color: isDefault ? ThemeBackend.blue : ThemeBackend.subtext0
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: Audio.getNodeName(modelData)
                                        font.family: ThemeBackend.fontFamily
                                        font.weight: isDefault ? Font.Bold : Font.Medium
                                        font.pixelSize: panel.s(11)
                                        color: ThemeBackend.text
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: isDefault
                                        text: "󰄬"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: panel.s(14)
                                        color: ThemeBackend.blue
                                    }
                                }

                                MouseArea {
                                    id: devMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (dlgRoot.activeDialog === "audioOutput") Audio.setDefaultOutput(modelData);
                                        else Audio.setDefaultInput(modelData);
                                    }
                                }
                            }
                        }

                        Text {
                            visible: dlgRoot.activeDialog === "audioOutput" && Audio.apps.length > 0
                            Layout.topMargin: panel.s(6)
                            text: "Application Volume"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(11)
                            color: ThemeBackend.subtext0
                        }

                        Repeater {
                            model: dlgRoot.activeDialog === "audioOutput" ? Audio.apps : []
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: panel.s(48)
                                radius: panel.s(10)
                                color: ThemeBackend.surface0

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: panel.s(8)
                                    spacing: panel.s(4)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: Audio.getNodeAppName(modelData)
                                            font.family: ThemeBackend.fontFamily
                                            font.weight: Font.Bold
                                            font.pixelSize: panel.s(10)
                                            color: ThemeBackend.text
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: (modelData.audio ? Math.round(modelData.audio.volume * 100) : 0) + "%"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: panel.s(10)
                                            color: ThemeBackend.subtext0
                                        }
                                    }

                                    Draggable {
                                        Layout.fillWidth: true
                                        implicitHeight: panel.s(12)
                                        from: 0; to: 100; stepSize: 1
                                        value: modelData.audio ? Math.round(modelData.audio.volume * 100) : 0
                                        backgroundColor: ThemeBackend.surface1
                                        accentColor: ThemeBackend.blue
                                        handleSize: panel.s(14)
                                        onMoved: (val) => Audio.setVolume(modelData, Math.round(val))
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. NIGHT LIGHT TEMPERATURE DIALOG
            ColumnLayout {
                visible: dlgRoot.activeDialog === "nightLight"
                Layout.fillWidth: true
                spacing: panel.s(10)

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: "Warmth: " + Gamma.kelvinFromTemp(nightTempSlider.value) + "K"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(12)
                        color: ThemeBackend.text
                    }

                    ClickButton {
                        Layout.preferredWidth: panel.s(90)
                        Layout.preferredHeight: panel.s(30)
                        cornerRadius: panel.s(8)
                        buttonText: Gamma.isAnyEnabled() ? "Enabled" : "Disabled"
                        textFontSize: panel.s(11)
                        accentColor: Gamma.isAnyEnabled() ? ThemeBackend.peach : ThemeBackend.surface1
                        textColor: Gamma.isAnyEnabled() ? ThemeBackend.crust : ThemeBackend.text
                        onTriggered: Gamma.setEnabled("", !Gamma.isAnyEnabled())
                    }
                }

                Draggable {
                    id: nightTempSlider
                    Layout.fillWidth: true
                    implicitHeight: panel.s(20)
                    from: 0; to: 100; stepSize: 1
                    value: Gamma.getSavedTemperature("")
                    backgroundColor: ThemeBackend.surface1
                    accentColor: ThemeBackend.peach
                    handleSize: panel.s(22)
                    onDragFinished: Gamma.setTemperature(Math.round(value))
                    onMoved: (val) => {
                        value = Math.round(val);
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Qt.alpha(ThemeBackend.surface1, 0.7)
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: panel.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: "Automated schedule"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: panel.s(11)
                        color: ThemeBackend.text
                    }

                    Toggle {
                        id: nightAutoToggle
                        checked: Gamma.getSavedAuto("")
                        accentColor: ThemeBackend.peach
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        implicitHeight: panel.s(26)
                        onToggled: function(c) {
                            if (c && !Gamma.isAnyEnabled()) Gamma.setEnabled("", true); // turn the filter on so the schedule has an effect
                            Gamma.setAuto("", c);
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: nightAutoToggle.checked
                    spacing: panel.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: "Custom schedule"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: panel.s(11)
                        color: ThemeBackend.text
                    }

                    Toggle {
                        id: nightCustomToggle
                        checked: Gamma.getSavedCustomSchedule("")
                        accentColor: ThemeBackend.peach
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        implicitHeight: panel.s(26)
                        onToggled: function(c) { Gamma.setCustomSchedule("", c) }
                    }
                }

                Item {
                    id: nightHoursItem
                    Layout.fillWidth: true
                    visible: nightAutoToggle.checked && nightCustomToggle.checked
                    implicitHeight: nightHoursColumn.implicitHeight

                    ColumnLayout {
                        id: nightHoursColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: panel.s(2)

                        Text {
                            Layout.fillWidth: true
                            text: "Night light hours"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: panel.s(11)
                            color: ThemeBackend.text
                        }

                        TimeRangeSlider {
                            id: nightHoursSlider
                            Layout.fillWidth: true
                            start: Gamma.getSavedCustomHours("").start
                            end: Gamma.getSavedCustomHours("").end
                            accentColor: ThemeBackend.peach
                            trackColor: ThemeBackend.surface2
                            textColor: ThemeBackend.text
                            subTextColor: ThemeBackend.subtext0
                            onCommitted: function(st, en) {
                                Gamma.setCustomTimes("", st, en);
                            }
                        }
                    }
                }

                Connections {
                    target: Gamma
                    function onSettingsChanged() {
                        nightAutoToggle.checked = Gamma.getSavedAuto("");
                        nightCustomToggle.checked = Gamma.getSavedCustomSchedule("");
                        let h = Gamma.getSavedCustomHours("");
                        nightHoursSlider.start = h.start;
                        nightHoursSlider.end = h.end;
                        if (!nightTempSlider.isDragging) {
                            nightTempSlider.value = Gamma.getSavedTemperature("");
                        }
                    }
                }
            }

            // 5. POWER & SESSION OVERLAY MENU
            ColumnLayout {
                visible: dlgRoot.activeDialog === "power"
                Layout.fillWidth: true
                spacing: panel.s(8)

                SystemPanelPowerActions {
                    panel: dlgRoot.panel
                    Layout.preferredHeight: panel.s(70)
                    Layout.maximumHeight: panel.s(70)
                }

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰍃"
                    buttonText: "Logout Session"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onTriggered: {
                        dlgRoot.close();
                        panel.closeAnim.start();
                        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/exit.sh"]);
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "Hold Lock / Sleep / Reboot / Poweroff to confirm"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: panel.s(10)
                    color: ThemeBackend.subtext0
                }
            }

            // 6. MORE / OVERFLOW MENU (matching inir overflowMenu)
            ColumnLayout {
                visible: dlgRoot.activeDialog === "more"
                Layout.fillWidth: true
                spacing: panel.s(6)

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰸉"
                    buttonText: "Wallpaper Picker"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onTriggered: {
                        dlgRoot.close();
                        panel.switchAppWidget("wallpaper", "");
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰏫"
                    buttonText: panel.editMode ? "Done Arranging Toggles" : "Arrange Quick Toggles"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: panel.editMode ? ThemeBackend.blue : ThemeBackend.surface1
                    textColor: panel.editMode ? ThemeBackend.crust : ThemeBackend.text
                    onTriggered: {
                        panel.editMode = !panel.editMode;
                        dlgRoot.close();
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰎈"
                    buttonText: panel.showMediaCard ? "Hide Media Card" : "Show Media Card"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: panel.showMediaCard ? ThemeBackend.blue : ThemeBackend.surface1
                    textColor: panel.showMediaCard ? ThemeBackend.crust : ThemeBackend.text
                    onTriggered: {
                        panel.showMediaCard = !panel.showMediaCard;
                        dlgRoot.close();
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰍛"
                    buttonText: "System Monitor & Stats"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onTriggered: {
                        dlgRoot.close();
                        panel.openBottomTab(3);
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(36)
                    cornerRadius: panel.s(10)
                    buttonIcon: "󰑓"
                    buttonText: "Reload Shell"
                    textFontSize: panel.s(12)
                    iconFontSize: panel.s(15)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onTriggered: {
                        dlgRoot.close();
                        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/reload.sh"]);
                    }
                }
            }
        }
    }
}
