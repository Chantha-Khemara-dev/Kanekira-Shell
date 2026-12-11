import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

GuideTab {
    id: aboutTabRoot

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { aboutTabRoot.brutalCfgRev++; }
        function onSettingsLoaded() { aboutTabRoot.brutalCfgRev++; }
        function onRawSettingsChanged() { aboutTabRoot.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void aboutTabRoot.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    function brutalAccentAt(idx) {
        const list = [brutalYellow, brutalPurple, brutalTeal, brutalCoral, brutalYellow];
        return list[idx % list.length];
    }

    property real updateTransitionProgress: Updater.updateAvailable ? 1.0 : 0.0
    Behavior on updateTransitionProgress {
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutQuint
        }
    }

    function activateTab() {
        if (typeof SystemInfo !== "undefined") {
            SystemInfo.fetch();
        }
    }

    onVisibleChanged: {
        if (visible) activateTab();
    }

    Component.onCompleted: {
        if (visible) activateTab();
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight + rootObj.s(32)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: rootObj.s(24)
            anchors.rightMargin: rootObj.s(24)
            anchors.topMargin: rootObj.s(16)
            spacing: rootObj.s(24)

            Item {
                id: headerArea
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(12)
                Layout.bottomMargin: rootObj.s(8)
                implicitHeight: Math.max(brandingContainer.implicitHeight, updatePanel.implicitHeight)

                readonly property real brandingW: rootObj.s(220)
                readonly property real panelW: rootObj.s(275)
                readonly property real gapW: rootObj.s(28)

                readonly property real collapsedX: (width - brandingW) / 2
                readonly property real expandedX: (width - (brandingW + gapW + panelW)) / 2

                Item {
                    id: brandingContainer
                    width: headerArea.brandingW
                    implicitHeight: brandingCol.implicitHeight
                    anchors.verticalCenter: parent.verticalCenter
                    x: headerArea.collapsedX + (headerArea.expandedX - headerArea.collapsedX) * aboutTabRoot.updateTransitionProgress

                    ColumnLayout {
                        id: brandingCol
                        anchors.centerIn: parent
                        spacing: rootObj.s(10)

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: rootObj.s(160)
                            height: width

                            Image {
                                id: aboutLogo
                                anchors.fill: parent
                                source: "file://" + (typeof Caching !== "undefined" && Caching.serpantinumDir ? Caching.serpantinumDir : (rootObj && rootObj.appPaths ? rootObj.appPaths.serpantinumDir : "")) + "/assets/logo.svg"
                                sourceSize: Qt.size(512, 512)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                antialiasing: true
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: aboutLogo
                                brightness: 1.0
                                colorization: 1.0
                                colorizationColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalPurple : ThemeBackend.mauve
                                autoPaddingEnabled: false
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: rootObj.s(4)

                            Text {
                                text: I18n.t("guide.about.title")
                                font.family: ThemeBackend.fontFamily
                                font.weight: aboutTabRoot.isBrutal ? Font.Black : Font.Bold
                                font.pixelSize: rootObj.s(22)
                                color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: I18n.t("guide.about.version_by", {
                                    version: (Updater.localVersion !== "..." ? Updater.localVersion : (rootObj.dotsVersion !== "Loading..." && rootObj.dotsVersion !== I18n.t("guide.about.loading") ? rootObj.dotsVersion : "2.0.0")),
                                    author: "@ilyamiro"
                                })
                                font.family: ThemeBackend.fontFamily
                                font.weight: aboutTabRoot.isBrutal ? Font.Bold : Font.Normal
                                font.pixelSize: rootObj.s(13)
                                color: aboutTabRoot.isBrutal ? "#3d352e" : ThemeBackend.subtext0
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }

                Item {
                    id: updatePanel
                    width: headerArea.panelW
                    anchors.verticalCenter: parent.verticalCenter
                    x: brandingContainer.x + brandingContainer.width + headerArea.gapW
                    implicitHeight: updateCol.implicitHeight
                    visible: opacity > 0.001
                    opacity: aboutTabRoot.updateTransitionProgress
                    transform: Translate { x: rootObj.s(16) * (1.0 - aboutTabRoot.updateTransitionProgress) }

                    ColumnLayout {
                        id: updateCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: rootObj.s(12)

                        Text {
                            Layout.alignment: Qt.AlignLeft
                            Layout.bottomMargin: rootObj.s(4)
                            text: "Update available v" + Updater.remoteVersion
                            font.family: ThemeBackend.fontFamily
                            font.weight: aboutTabRoot.isBrutal ? Font.Black : Font.Bold
                            font.pixelSize: rootObj.s(18)
                            color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.mauve
                        }

                        ClickButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(36)
                            horizontalPadding: rootObj.s(14)
                            cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                            buttonText: "Changelog"
                            textFontSize: rootObj.s(12)
                            buttonIcon: "󰈙"
                            iconFontSize: rootObj.s(16)
                            accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalCream : ThemeBackend.surface0
                            textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text

                            onTriggered: Quickshell.execDetached(["xdg-open", "https://github.com/Chantha-Khemara-dev/Kanekira-Shell/blob/main/CHANGELOG.md"])
                        }

                        FillButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(38)
                            buttonText: "Update"
                            buttonIcon: "󰚰"
                            accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalTeal : ThemeBackend.green
                            baseColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalCream : ThemeBackend.surface0
                            hoverColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalYellow : Qt.alpha(ThemeBackend.green, 0.15)
                            textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.green
                            filledTextColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.crust
                            cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                            textFontSize: rootObj.s(12)
                            iconFontSize: rootObj.s(16)
                            fillDuration: 1200

                            onTriggered: {
                                let cmd = "if command -v kitty >/dev/null 2>&1; then kitty --hold bash -c 'curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash'; else ${TERM:-xterm} -hold -e bash -c 'curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/install/get.sh | bash'; fi";
                                Quickshell.execDetached(["bash", "-c", cmd]);
                                rootObj.dismissHost();
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: rootObj.s(16)

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: rootObj.s(8)

                    Repeater {
                        id: hwRepeater
                        model: [
                            { icon: "󰌢", label: I18n.t("guide.about.hardware.device_name"), value: (typeof SystemInfo !== "undefined" && SystemInfo.hostname !== "") ? SystemInfo.hostname : I18n.t("guide.about.unknown") },
                            { icon: "󰻠", label: I18n.t("guide.about.hardware.processor"), value: (typeof SystemInfo !== "undefined" && SystemInfo.cpuModel !== "") ? SystemInfo.cpuModel + (SystemInfo.cpuCores > 0 ? " (" + SystemInfo.cpuCores + ")" : "") : I18n.t("guide.about.unknown") },
                            { icon: "󰢮", label: I18n.t("guide.about.hardware.graphics"), value: (typeof SystemInfo !== "undefined" && SystemInfo.gpuModel !== "") ? SystemInfo.gpuModel : I18n.t("guide.about.unknown") },
                            { icon: "󰍛", label: I18n.t("guide.about.hardware.memory"), value: (typeof SystemInfo !== "undefined" && SystemInfo.totalRamGb > 0) ? SystemInfo.totalRamGb + " GB" : I18n.t("guide.about.unknown") },
                            { icon: "󰋊", label: I18n.t("guide.about.hardware.disk_capacity"), value: (typeof SystemInfo !== "undefined" && SystemInfo.diskTotalGb > 0) ? SystemInfo.diskUsedGb + " / " + SystemInfo.diskTotalGb + " GB" : I18n.t("guide.about.unknown") }
                        ]

                        Rectangle {
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: rowHwLayout.implicitHeight + rootObj.s(20)
                            radius: aboutTabRoot.isBrutal ? rootObj.s(9) : ThemeBackend.borderRadius
                            color: aboutTabRoot.isBrutal
                                ? aboutTabRoot.brutalCream
                                : (gf1.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4))
                            border.width: aboutTabRoot.isBrutal ? aboutTabRoot.brutalBorder : 0
                            border.color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : "transparent"

                            GlassFill {
                                id: gf1
                                visible: !aboutTabRoot.isBrutal
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                                tintAmount: 0.25
                            }

                            RowLayout {
                                id: rowHwLayout
                                anchors.left: parent.left
                                anchors.leftMargin: rootObj.s(14)
                                anchors.right: parent.right
                                anchors.rightMargin: rootObj.s(14)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: rootObj.s(12)

                                IconButton {
                                    enabled: false
                                    decorative: true
                                    size: rootObj.s(32)
                                    Layout.preferredWidth: rootObj.s(32)
                                    Layout.preferredHeight: rootObj.s(32)
                                    Layout.alignment: Qt.AlignVCenter
                                    cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                                    buttonIcon: modelData.icon
                                    iconFontSize: rootObj.s(16)
                                    accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalAccentAt(index) : ThemeBackend.surface0
                                    textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text
                                }

                                MarqueeText {
                                    text: modelData.label
                                    font.pixelSize: rootObj.s(12)
                                    font.weight: aboutTabRoot.isBrutal ? Font.Bold : Font.Normal
                                    color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text
                                    Layout.preferredWidth: rootObj.s(105)
                                    Layout.maximumWidth: rootObj.s(105)
                                    horizontalAlignment: Text.AlignLeft
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }

                                MarqueeText {
                                    text: modelData.value
                                    font.pixelSize: rootObj.s(12)
                                    font.weight: aboutTabRoot.isBrutal ? Font.Medium : Font.Normal
                                    color: aboutTabRoot.isBrutal ? "#3d352e" : ThemeBackend.subtext0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: rootObj.s(8)

                    Repeater {
                        id: sysRepeater
                        model: [
                            { icon: "⛁", label: I18n.t("guide.about.system.os_name"), value: (typeof SystemInfo !== "undefined" && SystemInfo.osName !== "") ? SystemInfo.osName : I18n.t("guide.about.system.default_os") },
                            { icon: "󰌽", label: I18n.t("guide.about.system.kernel_version"), value: (typeof SystemInfo !== "undefined" && SystemInfo.kernelVersion !== "") ? SystemInfo.kernelVersion : I18n.t("guide.about.unknown") },
                            { icon: "󰧨", label: I18n.t("guide.about.system.desktop"), value: (typeof SystemInfo !== "undefined" && SystemInfo.desktopEnv !== "") ? SystemInfo.desktopEnv : I18n.t("guide.about.unknown") },
                            { icon: "󰆍", label: I18n.t("guide.about.system.shell"), value: (typeof SystemInfo !== "undefined" && SystemInfo.shell !== "") ? SystemInfo.shell : I18n.t("guide.about.unknown") },
                            { icon: "󰔛", label: I18n.t("guide.about.system.uptime"), value: (typeof SystemInfo !== "undefined" && SystemInfo.uptime !== "") ? SystemInfo.uptime : I18n.t("guide.about.unknown") }
                        ]

                        Rectangle {
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: rowSysLayout.implicitHeight + rootObj.s(20)
                            radius: aboutTabRoot.isBrutal ? rootObj.s(9) : ThemeBackend.borderRadius
                            color: aboutTabRoot.isBrutal
                                ? aboutTabRoot.brutalCream
                                : (gf2.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4))
                            border.width: aboutTabRoot.isBrutal ? aboutTabRoot.brutalBorder : 0
                            border.color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : "transparent"

                            GlassFill {
                                id: gf2
                                visible: !aboutTabRoot.isBrutal
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                                tintAmount: 0.25
                            }

                            RowLayout {
                                id: rowSysLayout
                                anchors.left: parent.left
                                anchors.leftMargin: rootObj.s(14)
                                anchors.right: parent.right
                                anchors.rightMargin: rootObj.s(14)
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: rootObj.s(12)

                                IconButton {
                                    enabled: false
                                    decorative: true
                                    size: rootObj.s(32)
                                    Layout.preferredWidth: rootObj.s(32)
                                    Layout.preferredHeight: rootObj.s(32)
                                    Layout.alignment: Qt.AlignVCenter
                                    cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                                    buttonIcon: modelData.icon
                                    iconFontSize: rootObj.s(16)
                                    accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalAccentAt(index + 2) : ThemeBackend.surface0
                                    textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text
                                }

                                MarqueeText {
                                    text: modelData.label
                                    font.pixelSize: rootObj.s(12)
                                    font.weight: aboutTabRoot.isBrutal ? Font.Bold : Font.Normal
                                    color: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text
                                    Layout.preferredWidth: rootObj.s(105)
                                    Layout.maximumWidth: rootObj.s(105)
                                    horizontalAlignment: Text.AlignLeft
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }

                                MarqueeText {
                                    text: modelData.value
                                    font.pixelSize: rootObj.s(12)
                                    font.weight: aboutTabRoot.isBrutal ? Font.Medium : Font.Normal
                                    color: aboutTabRoot.isBrutal ? "#3d352e" : ThemeBackend.subtext0
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignRight
                                    active: aboutTabRoot.visible && (!rootObj || rootObj.visible)
                                    marqueeSpacing: rootObj.s(30)
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: rootObj.s(12)

                ClickButton {
                    Layout.preferredWidth: rootObj.s(195)
                    Layout.preferredHeight: rootObj.s(42)
                    horizontalPadding: rootObj.s(12)
                    cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                    buttonText: "Windows 11 UI (Mode 2)"
                    textFontSize: rootObj.s(12)
                    buttonIcon: "󰖳"
                    iconFontSize: rootObj.s(15)
                    accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalPurple : ThemeBackend.mauve
                    textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.crust

                    onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "win11"])
                }

                ClickButton {
                    Layout.preferredWidth: rootObj.s(195)
                    Layout.preferredHeight: rootObj.s(42)
                    horizontalPadding: rootObj.s(12)
                    cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                    buttonText: "Caelestia Shell (Mode 3)"
                    textFontSize: rootObj.s(12)
                    buttonIcon: "󰔉"
                    iconFontSize: rootObj.s(15)
                    accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalTeal : ThemeBackend.blue
                    textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.crust

                    onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "caelestia"])
                }

                ClickButton {
                    Layout.preferredWidth: rootObj.s(220)
                    Layout.preferredHeight: rootObj.s(42)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: aboutTabRoot.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                    buttonText: I18n.t("guide.about.github_repo")
                    textFontSize: rootObj.s(13)
                    buttonIcon: "󰊤"
                    iconFontSize: rootObj.s(16)
                    accentColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalYellow : ThemeBackend.surface0
                    textColor: aboutTabRoot.isBrutal ? aboutTabRoot.brutalInk : ThemeBackend.text

                    onTriggered: Quickshell.execDetached(["xdg-open", "https://github.com/Chantha-Khemara-dev/Kanekira-Shell"])
                }
            }
        }
    }
}