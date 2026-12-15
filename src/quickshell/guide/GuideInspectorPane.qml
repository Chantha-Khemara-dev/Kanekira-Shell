import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: inspector
    required property var popup

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { inspector.brutalCfgRev++; }
        function onSettingsLoaded() { inspector.brutalCfgRev++; }
        function onRawSettingsChanged() { inspector.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void inspector.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    function brutalIconGlyphColor(col) {
        if (!col) return inspector.brutalInk;
        return Qt.darker(col, 1.55);
    }

    function s(val) { return popup ? popup.s(val) : Scaler.s(val); }

    function titleCase(str) {
        let txt = String(str || "").trim();
        if (txt === "") return "";
        return txt.charAt(0).toUpperCase() + txt.slice(1);
    }

    readonly property string userName: Quickshell.env("USER") || "User"
    readonly property string avatarSource: {
        let rev = (typeof Config !== "undefined") ? Config.revision : 0;
        let gen = (typeof Config !== "undefined") ? Config.getSetting("general", {}) : {};
        let p = gen.avatarPath ? String(gen.avatarPath).trim() : "";
        if (p !== "") return p.startsWith("file://") ? p : ("file://" + p);
        return "file://" + Quickshell.env("HOME") + "/.face";
    }
    readonly property string greetingText: {
        let h = new Date().getHours();
        if (h < 12) return I18n.t("guide.greeting.morning", "Good morning");
        if (h < 18) return I18n.t("guide.greeting.afternoon", "Good afternoon");
        return I18n.t("guide.greeting.evening", "Good night");
    }
    readonly property string clockFormatLabel: {
        let fmt = (typeof Config !== "undefined") ? Config.getSetting("bar.time.format", "HH:mm:ss") : "HH:mm:ss";
        fmt = String(fmt || "");
        return (fmt.indexOf("h") !== -1 || fmt.indexOf("a") !== -1 || fmt.indexOf("A") !== -1) ? "12-hour (AM/PM)" : "24-hour";
    }

    readonly property var activePlayer: {
        if (typeof Mpris === "undefined" || !Mpris.players || !Mpris.players.values) return null;
        let list = Mpris.players.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].isPlaying) return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property var summaryRows: {
        let rev = (typeof Config !== "undefined") ? Config.revision : 0;
        let themeCfg = (typeof Config !== "undefined") ? Config.getSetting("theme", {}) : {};
        let dockCfg = (typeof Config !== "undefined") ? Config.getSetting("dock", {}) : {};
        let barCfg = (typeof Config !== "undefined") ? Config.getSetting("bar", {}) : {};
        return [
            { num: "01", icon: "󰔎", color: ThemeBackend.blue,  title: "Color mode",    val: (themeCfg.mode === "light" ? "Light" : "Dark"), tab: "theme" },
            { num: "02", icon: "󰞁", color: ThemeBackend.mauve, title: "Corner radius", val: ThemeBackend.borderRadius + "px", tab: "theme" },
            { num: "03", icon: "󰃟", color: ThemeBackend.teal,  title: "Opacity",       val: Math.round(ThemeBackend.elementOpacity * 100) + "%", tab: "theme" },
            { num: "04", icon: "󰂵", color: ThemeBackend.peach, title: "Glass & Blur",  val: ThemeBackend.gameModeOverride ? "Game Mode" : (ThemeBackend.liquidGlass ? "Liquid" : (ThemeBackend.blurBackground ? "Blur" : "Off")), tab: "theme" },
            { num: "05", icon: "󰖲", color: ThemeBackend.green, title: "Bar style",     val: inspector.titleCase(barCfg.style || "modular"), tab: "bar" },
            { num: "06", icon: "󰘔", color: ThemeBackend.blue,  title: "Dock auto-hide",val: (dockCfg.smartAutohide !== false ? "Smart" : (dockCfg.autohide ? "On" : "Off")), tab: "dock" },
            { num: "07", icon: "󰛖", color: ThemeBackend.mauve, title: "Shell font",    val: ThemeBackend.fontFamily, tab: "theme" },
            { num: "08", icon: "󱂬", color: ThemeBackend.teal,  title: ((typeof Compositor !== "undefined" && Compositor.name === "niri") || Boolean(Quickshell.env("NIRI_SOCKET"))) ? "Niri" : "Hyprland", val: "Gaps & Blur", tab: "hyprland" },
            { num: "09", icon: "󰅐", color: ThemeBackend.sapphire, title: "Clock format", val: inspector.clockFormatLabel, tab: "general" }
        ];
    }

    antialiasing: true
    clip: true
    // Keep the pane readable over the wallpaper/desktop widgets. Normal "blur"
    // mode is handled by Hyprland's native layerrule, so no fake wallpaper blur.
    color: inspector.isBrutal
        ? inspector.brutalCream
        : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.rgba(ThemeBackend.mantle.r, ThemeBackend.mantle.g, ThemeBackend.mantle.b, Math.max(0.82, ThemeBackend.elementOpacity)))
    topRightRadius: !I18n.rtl ? (inspector.isBrutal ? s(12) : ThemeBackend.clampedBorderRadius) : 0
    bottomRightRadius: !I18n.rtl ? (inspector.isBrutal ? s(12) : ThemeBackend.clampedBorderRadius) : 0
    topLeftRadius: I18n.rtl ? (inspector.isBrutal ? s(12) : ThemeBackend.clampedBorderRadius) : 0
    bottomLeftRadius: I18n.rtl ? (inspector.isBrutal ? s(12) : ThemeBackend.clampedBorderRadius) : 0

    // Left hairline / brutal divider
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: inspector.isBrutal ? inspector.brutalBorder : 1
        color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.subtleBorder(0.08)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: s(20)
        anchors.bottomMargin: s(16)
        anchors.leftMargin: s(16)
        anchors.rightMargin: s(16)
        spacing: s(12)

        // ── User Profile Header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: s(10)

            Rectangle {
                width: s(38)
                height: s(38)
                radius: s(19)
                color: inspector.isBrutal
                    ? Qt.alpha(inspector.brutalPurple, 0.24)
                    : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.2)
                border.width: inspector.isBrutal ? inspector.brutalBorder : 1
                border.color: inspector.isBrutal
                    ? inspector.brutalInk
                    : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.45)

                Item {
                    id: avatarMask
                    anchors.fill: parent
                    anchors.margins: inspector.isBrutal ? 2 : 1
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "white"
                    }
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: inspector.isBrutal ? 2 : 1
                    visible: avatarImg.status === Image.Ready
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: avatarMask
                    }

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: inspector.avatarSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: avatarImg.status !== Image.Ready
                    text: "󰀄"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(18)
                    color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.mauve
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: inspector.popup.gotoTab("general")
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(1)
                Text {
                    text: inspector.greetingText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(10)
                    font.weight: inspector.isBrutal ? Font.Bold : Font.Normal
                    color: inspector.isBrutal ? inspector.brutalInkSub : ThemeBackend.subtext0
                }
                Text {
                    text: inspector.userName
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(13)
                    font.weight: inspector.isBrutal ? Font.Black : Font.Bold
                    color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: Qt.formatDate(new Date(), "ddd dd MMM")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(10)
                    font.weight: inspector.isBrutal ? Font.Bold : Font.Normal
                    color: inspector.isBrutal ? inspector.brutalInkSub : ThemeBackend.subtext0
                }
            }

            IconButton {
                size: s(32)
                cornerRadius: inspector.isBrutal ? s(8) : s(16)
                buttonIcon: "󰂚"
                iconFontSize: s(15)
                accentColor: inspector.isBrutal ? inspector.brutalYellow : ThemeBackend.subtleFill(0.07)
                textColor: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
                onClicked: inspector.popup.gotoTab("notifications")
            }
        }

        // ── Section Header ("Yours / Overview") ──
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(2)
            Text {
                text: "Yours"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(10)
                font.weight: inspector.isBrutal ? Font.Bold : Font.Normal
                color: inspector.isBrutal ? inspector.brutalInkSub : ThemeBackend.subtext0
            }
            Text {
                text: "Overview"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(15)
                font.weight: inspector.isBrutal ? Font.Black : Font.Bold
                color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
            }
        }

        // ── Numbered Quick Overview List ──
        Flickable {
            id: summaryFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: summaryCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: summaryCol
                width: parent.width
                // Stretch rows to the visible area so there is no dead gap,
                // but keep scrolling when there is not enough room.
                height: Math.max(summaryFlick.height, implicitHeight)
                spacing: inspector.isBrutal ? s(5) : s(2)

                Repeater {
                    model: inspector.summaryRows

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: s(40)
                        Layout.preferredHeight: s(44)
                        implicitHeight: s(44)
                        radius: inspector.isBrutal ? s(8) : s(10)
                        color: inspector.isBrutal
                            ? (rowHover.containsMouse ? "#ffffff" : inspector.brutalCreamAlt)
                            : (rowHover.containsMouse ? ThemeBackend.subtleFill(0.07) : ThemeBackend.subtleFill(0.025))
                        border.width: inspector.isBrutal ? Math.max(1.5, Math.round(s(1.6))) : 0
                        border.color: inspector.isBrutal ? inspector.brutalInk : "transparent"
                        Behavior on color { ColorAnimation { duration: 110 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(6)
                            anchors.rightMargin: s(8)
                            spacing: s(10)

                            Rectangle {
                                width: s(28)
                                height: s(28)
                                radius: s(8)
                                color: inspector.isBrutal ? Qt.alpha(modelData.color, 0.28) : modelData.color
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(14)
                                    color: inspector.isBrutal
                                        ? inspector.brutalIconGlyphColor(modelData.color)
                                        : ThemeBackend.onColor(modelData.color)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: s(1)
                                Text {
                                    text: modelData.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.weight: inspector.isBrutal ? Font.Black : Font.Bold
                                    color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.val
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    font.weight: inspector.isBrutal ? Font.Bold : Font.Normal
                                    color: inspector.isBrutal ? inspector.brutalInkSub : ThemeBackend.subtext0
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Text {
                                Layout.preferredWidth: s(20)
                                horizontalAlignment: Text.AlignRight
                                rightPadding: s(2)
                                text: modelData.num
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10)
                                font.weight: inspector.isBrutal ? Font.Black : Font.Normal
                                color: inspector.isBrutal
                                    ? (rowHover.containsMouse ? inspector.brutalPurple : inspector.brutalInk)
                                    : (rowHover.containsMouse ? ThemeBackend.mauve : ThemeBackend.overlay1)
                                Behavior on color { ColorAnimation { duration: 110 } }
                            }
                        }

                        MouseArea {
                            id: rowHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: inspector.popup.gotoTab(modelData.tab)
                        }
                    }
                }
            }
        }

        // ── Bottom Mini Media Player Card ──
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: s(58)
            radius: inspector.isBrutal ? s(9) : s(12)
            color: inspector.isBrutal
                ? inspector.brutalCreamAlt
                : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.72)
            border.width: inspector.isBrutal ? inspector.brutalBorder : 1
            border.color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.subtleBorder(0.10)

            RowLayout {
                anchors.fill: parent
                anchors.margins: s(10)
                spacing: s(10)

                Rectangle {
                    width: s(36)
                    height: s(36)
                    radius: s(9)
                    color: inspector.isBrutal ? Qt.alpha(inspector.brutalPurple, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.18)
                    border.width: inspector.isBrutal ? Math.max(1.5, Math.round(s(1.5))) : 1
                    border.color: inspector.isBrutal ? inspector.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.35)
                    Text {
                        anchors.centerIn: parent
                        text: "󰎈"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(17)
                        color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.mauve
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: s(1)
                    Text {
                        text: (inspector.activePlayer && inspector.activePlayer.trackTitle) ? inspector.activePlayer.trackTitle : "Nothing playing"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(11)
                        font.weight: inspector.isBrutal ? Font.Black : Font.Bold
                        color: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: (inspector.activePlayer && inspector.activePlayer.trackArtist) ? inspector.activePlayer.trackArtist : "Play some music"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        font.weight: inspector.isBrutal ? Font.Bold : Font.Normal
                        color: inspector.isBrutal ? inspector.brutalInkSub : ThemeBackend.subtext0
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                IconButton {
                    visible: inspector.activePlayer !== null
                    size: s(28)
                    cornerRadius: inspector.isBrutal ? s(7) : s(14)
                    buttonIcon: (inspector.activePlayer && inspector.activePlayer.isPlaying) ? "󰏤" : "󰐊"
                    iconFontSize: s(13)
                    accentColor: inspector.isBrutal ? inspector.brutalYellow : ThemeBackend.subtleFill(0.1)
                    textColor: inspector.isBrutal ? inspector.brutalInk : ThemeBackend.text
                    onClicked: if (inspector.activePlayer) inspector.activePlayer.togglePlaying()
                }
            }
        }
    }
}