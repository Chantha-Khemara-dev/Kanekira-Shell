import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: dialogRoot
    required property var window

    readonly property bool isOpen: window.visible && window.activeMode === "wifi" && window.pendingWifiId !== "" && window.pendingWifiEnterprise

    anchors.fill: parent
    z: 60
    visible: opacity > 0.01
    opacity: isOpen ? 1.0 : 0.0
    Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    property string eapMethod: "peap"
    property string phase2Auth: "mschapv2"
    property string caMode: "none" // "none" | "system" | "file"
    property string caCertPath: ""
    property bool showPwd: false
    property bool isBusy: window.connectingId !== "" && window.connectingId === window.pendingWifiId

    function closeDialog() {
        window.pendingWifiId = "";
        window.pendingWifiSsid = "";
        window.pendingWifiEnterprise = false;
        window.enterpriseError = "";
        window.forceActiveFocus();
    }

    function submit() {
        if (isBusy) return;
        let idText = identityField.text.trim();
        let pwdText = passwordField.text;
        if (idText === "" || pwdText === "") {
            window.enterpriseError = "Please enter both Identity and Password.";
            return;
        }
        if (caMode === "file" && caCertPath.trim() === "") {
            window.enterpriseError = "Please select a CA certificate file or choose None.";
            return;
        }
        window.connectEnterpriseWifi(
            window.pendingWifiSsid,
            eapMethod,
            phase2Auth,
            idText,
            pwdText,
            anonField.text.trim(),
            caMode,
            caCertPath.trim()
        );
    }

    onIsOpenChanged: {
        if (isOpen) {
            identityField.text = "";
            passwordField.text = "";
            anonField.text = "";
            caCertPath = "";
            caMode = "none";
            eapMethod = "peap";
            phase2Auth = "mschapv2";
            showPwd = false;
            window.enterpriseError = "";
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 60
        onTriggered: identityField.forceActiveFocus()
    }

    Process {
        id: certPickerProc
        command: [
            "bash", "-c",
            "if command -v kdialog >/dev/null 2>&1; then " +
            "kdialog --getopenfilename \"$HOME\" '*.crt *.pem *.cer *.der|Certificate Files'; " +
            "elif command -v zenity >/dev/null 2>&1; then " +
            "zenity --file-selection --title='Select CA Certificate' --file-filter='Certificates | *.crt *.pem *.cer *.der' --file-filter='All files | *'; " +
            "fi"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let picked = this.text.trim();
                if (picked !== "") {
                    dialogRoot.caCertPath = picked;
                    dialogRoot.caMode = "file";
                }
            }
        }
    }

    // Dim backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55)
        radius: ThemeBackend.borderRadius

        MouseArea {
            anchors.fill: parent
            onClicked: if (!dialogRoot.isBusy) dialogRoot.closeDialog()
        }
    }

    // Card container (fills the popup cleanly)
    Rectangle {
        id: card
        anchors.fill: parent
        anchors.margins: window.s(16)
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.base
        border.color: Qt.alpha(window.activeColor, 0.35)
        border.width: 1
        scale: dialogRoot.isOpen ? 1.0 : 0.96
        Behavior on scale { enabled: window.visible; NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

        // Absorb clicks inside card
        MouseArea { anchors.fill: parent }

        Keys.onEscapePressed: if (!dialogRoot.isBusy) dialogRoot.closeDialog()

        Flickable {
            anchors.fill: parent
            anchors.margins: window.s(20)
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: contentCol
                width: parent.width
                spacing: window.s(12)

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: window.s(10)

                    Rectangle {
                        Layout.preferredWidth: window.s(34)
                        Layout.preferredHeight: window.s(34)
                        radius: width / 2
                        color: Qt.alpha(window.activeColor, 0.18)
                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: window.s(18)
                            color: window.activeColor
                            text: "󰤨"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(1)
                        Text {
                            Layout.fillWidth: true
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: window.s(14)
                            color: ThemeBackend.text
                            text: window.pendingWifiSsid
                            elide: Text.ElideRight
                        }
                        Text {
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(11)
                            color: ThemeBackend.subtext0
                            text: "Enterprise Wi-Fi (802.1X)"
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: window.s(26)
                        Layout.preferredHeight: window.s(26)
                        radius: width / 2
                        color: closeMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            color: ThemeBackend.subtext0
                            text: "✕"
                        }
                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !dialogRoot.isBusy
                            onClicked: dialogRoot.closeDialog()
                        }
                    }
                }

                // EAP Method + Phase 2 Auth row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: window.s(12)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(5)
                        Text {
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(11)
                            font.weight: Font.Medium
                            color: ThemeBackend.subtext0
                            text: "EAP Method"
                        }
                        RowLayout {
                            spacing: window.s(6)
                            Repeater {
                                model: [
                                    { key: "peap", label: "PEAP" },
                                    { key: "ttls", label: "TTLS" },
                                    { key: "pwd", label: "PWD" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: window.s(30)
                                    radius: ThemeBackend.borderRadius * 0.7
                                    color: dialogRoot.eapMethod === modelData.key ? window.activeColor : ThemeBackend.surface0
                                    Text {
                                        anchors.centerIn: parent
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: window.s(11)
                                        font.weight: Font.Bold
                                        color: dialogRoot.eapMethod === modelData.key ? ThemeBackend.crust : ThemeBackend.text
                                        text: modelData.label
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: !dialogRoot.isBusy
                                        onClicked: dialogRoot.eapMethod = modelData.key
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(5)
                        visible: dialogRoot.eapMethod === "peap" || dialogRoot.eapMethod === "ttls"
                        Text {
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(11)
                            font.weight: Font.Medium
                            color: ThemeBackend.subtext0
                            text: "Phase 2 Auth"
                        }
                        RowLayout {
                            spacing: window.s(6)
                            Repeater {
                                model: [
                                    { key: "mschapv2", label: "MSCHAPv2" },
                                    { key: "pap", label: "PAP" },
                                    { key: "gtc", label: "GTC" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: window.s(30)
                                    radius: ThemeBackend.borderRadius * 0.7
                                    color: dialogRoot.phase2Auth === modelData.key ? window.activeColor : ThemeBackend.surface0
                                    Text {
                                        anchors.centerIn: parent
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: window.s(11)
                                        font.weight: Font.Bold
                                        color: dialogRoot.phase2Auth === modelData.key ? ThemeBackend.crust : ThemeBackend.text
                                        text: modelData.label
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        enabled: !dialogRoot.isBusy
                                        onClicked: dialogRoot.phase2Auth = modelData.key
                                    }
                                }
                            }
                        }
                    }
                }

                // Identity (Username)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: window.s(4)
                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        text: "Identity (Username)"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(34)
                        radius: ThemeBackend.borderRadius * 0.8
                        color: ThemeBackend.surface0
                        border.color: identityField.activeFocus ? window.activeColor : "transparent"
                        border.width: 1

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: window.s(10)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            color: ThemeBackend.overlay0
                            text: "e.g. student@school.edu"
                            visible: identityField.text === ""
                        }
                        TextInput {
                            id: identityField
                            anchors.fill: parent
                            anchors.leftMargin: window.s(10)
                            anchors.rightMargin: window.s(10)
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            color: ThemeBackend.text
                            clip: true
                            enabled: !dialogRoot.isBusy
                            KeyNavigation.tab: passwordField
                            onAccepted: passwordField.forceActiveFocus()
                        }
                    }
                }

                // Password
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: window.s(4)
                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        text: "Password"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(34)
                        radius: ThemeBackend.borderRadius * 0.8
                        color: ThemeBackend.surface0
                        border.color: passwordField.activeFocus ? window.activeColor : "transparent"
                        border.width: 1

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: window.s(10)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            color: ThemeBackend.overlay0
                            text: "Enter password"
                            visible: passwordField.text === ""
                        }
                        TextInput {
                            id: passwordField
                            anchors.fill: parent
                            anchors.leftMargin: window.s(10)
                            anchors.rightMargin: window.s(34)
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            color: ThemeBackend.text
                            echoMode: dialogRoot.showPwd ? TextInput.Normal : TextInput.Password
                            clip: true
                            enabled: !dialogRoot.isBusy
                            KeyNavigation.tab: anonField
                            KeyNavigation.backtab: identityField
                            onAccepted: dialogRoot.submit()
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: window.s(10)
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: window.s(15)
                            color: eyeMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0
                            text: dialogRoot.showPwd ? "󰈉" : "󰈈"
                            MouseArea {
                                id: eyeMa
                                anchors.fill: parent
                                anchors.margins: -window.s(4)
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dialogRoot.showPwd = !dialogRoot.showPwd
                            }
                        }
                    }
                }

                // CA Certificate
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: window.s(4)
                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        text: "CA Certificate"
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(4)
                        Repeater {
                            model: [
                                { key: "none", label: "None (Ignore)" },
                                { key: "system", label: "System CA" },
                                { key: "file", label: "File (.crt/.pem)" }
                            ]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: window.s(30)
                                radius: ThemeBackend.borderRadius * 0.7
                                color: dialogRoot.caMode === modelData.key ? window.activeColor : ThemeBackend.surface0
                                Text {
                                    anchors.centerIn: parent
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: window.s(11)
                                    font.weight: Font.Bold
                                    color: dialogRoot.caMode === modelData.key ? ThemeBackend.crust : ThemeBackend.text
                                    text: modelData.label
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !dialogRoot.isBusy
                                    onClicked: dialogRoot.caMode = modelData.key
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: window.s(6)
                        visible: dialogRoot.caMode === "file"

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(30)
                            radius: ThemeBackend.borderRadius * 0.7
                            color: ThemeBackend.surface0
                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: window.s(8)
                                anchors.rightMargin: window.s(8)
                                verticalAlignment: Text.AlignVCenter
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(11)
                                color: dialogRoot.caCertPath !== "" ? ThemeBackend.text : ThemeBackend.overlay0
                                text: dialogRoot.caCertPath !== "" ? dialogRoot.caCertPath : "No certificate selected"
                                elide: Text.ElideMiddle
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: window.s(70)
                            Layout.preferredHeight: window.s(30)
                            radius: ThemeBackend.borderRadius * 0.7
                            color: browseMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                            border.color: Qt.alpha(window.activeColor, 0.5)
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(11)
                                font.weight: Font.Bold
                                color: ThemeBackend.text
                                text: "Browse"
                            }
                            MouseArea {
                                id: browseMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                enabled: !dialogRoot.isBusy && !certPickerProc.running
                                onClicked: certPickerProc.running = true
                            }
                        }
                    }
                }

                // Anonymous Identity (Optional)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: window.s(4)
                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        text: "Anonymous Identity (Optional)"
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(32)
                        radius: ThemeBackend.borderRadius * 0.8
                        color: ThemeBackend.surface0
                        border.color: anonField.activeFocus ? window.activeColor : "transparent"
                        border.width: 1

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: window.s(10)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(11)
                            color: ThemeBackend.overlay0
                            text: "Leave blank if not required"
                            visible: anonField.text === ""
                        }
                        TextInput {
                            id: anonField
                            anchors.fill: parent
                            anchors.leftMargin: window.s(10)
                            anchors.rightMargin: window.s(10)
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(11)
                            color: ThemeBackend.text
                            clip: true
                            enabled: !dialogRoot.isBusy
                            KeyNavigation.backtab: passwordField
                            onAccepted: dialogRoot.submit()
                        }
                    }
                }

                // Error banner
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: errorTxt.implicitHeight + window.s(12)
                    radius: ThemeBackend.borderRadius * 0.7
                    color: Qt.alpha(ThemeBackend.red, 0.16)
                    border.color: Qt.alpha(ThemeBackend.red, 0.5)
                    border.width: 1
                    visible: window.enterpriseError !== ""

                    Text {
                        id: errorTxt
                        anchors.fill: parent
                        anchors.margins: window.s(6)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: window.s(11)
                        color: ThemeBackend.red
                        wrapMode: Text.Wrap
                        text: window.enterpriseError
                    }
                }

                // Footer buttons
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: window.s(4)
                    spacing: window.s(8)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(34)
                        radius: ThemeBackend.borderRadius * 0.8
                        color: cancelMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            font.weight: Font.Bold
                            color: ThemeBackend.text
                            text: "Cancel"
                        }
                        MouseArea {
                            id: cancelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !dialogRoot.isBusy
                            onClicked: dialogRoot.closeDialog()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: window.s(34)
                        radius: ThemeBackend.borderRadius * 0.8
                        color: dialogRoot.isBusy ? ThemeBackend.surface1 : (connMa.containsMouse ? Qt.lighter(window.activeColor, 1.1) : window.activeColor)
                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: window.s(12)
                            font.weight: Font.Bold
                            color: ThemeBackend.crust
                            text: "Connect"
                            visible: !dialogRoot.isBusy
                        }
                        LoadingDots {
                            anchors.centerIn: parent
                            visible: dialogRoot.isBusy
                            dotCol: ThemeBackend.text
                        }
                        MouseArea {
                            id: connMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !dialogRoot.isBusy
                            onClicked: dialogRoot.submit()
                        }
                    }
                }
            }
        }
    }
}
