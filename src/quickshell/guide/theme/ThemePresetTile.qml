import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Rectangle {
    id: delegateContainer
    required property var tab
    required property var modelData
    required property int itemIndex
    readonly property var rootObj: tab ? tab.rootObj : null

    readonly property bool isBrutal: Boolean(delegateContainer.tab && delegateContainer.tab.brutalUi)
    readonly property color brutalInk: (delegateContainer.tab && delegateContainer.tab.brutalInk) ? delegateContainer.tab.brutalInk : "#141417"
    readonly property color brutalCream: (delegateContainer.tab && delegateContainer.tab.brutalCream) ? delegateContainer.tab.brutalCream : ThemeBackend.brutalCream
    readonly property color brutalYellow: (delegateContainer.tab && delegateContainer.tab.brutalYellow) ? delegateContainer.tab.brutalYellow : "#fee440"
    readonly property int brutalBorder: (delegateContainer.tab && delegateContainer.tab.brutalBorder)
        ? delegateContainer.tab.brutalBorder
        : Math.max(2, Math.round(s(2)))

    function s(v) {
        return delegateContainer.rootObj ? delegateContainer.rootObj.s(v) : v;
    }

    function toSafeColor(val, fallback) {
        if (val === undefined || val === null) return fallback;
        if (typeof val === "object" && val.r !== undefined && val.g !== undefined && val.b !== undefined) {
            return val;
        }
        let str = String(val).trim();
        if (str === "" || str === "transparent" || str === "undefined" || str === "null") {
            return fallback;
        }
        return str;
    }

    readonly property real tileRadius: delegateContainer.isBrutal ? s(8) : ThemeBackend.borderRadius
    readonly property bool isSelected: Boolean(delegateContainer.tab && delegateContainer.modelData && delegateContainer.tab.currentPreset === delegateContainer.modelData.name)
    readonly property bool onWallpaper: Boolean(!delegateContainer.isBrutal && delegateContainer.modelData && delegateContainer.modelData.isMatugen === true && delegateContainer.tab && delegateContainer.tab.currentWallpaperPath !== "")

    readonly property color baseC: {
        if (delegateContainer.onWallpaper) return "#0c0a09";
        let m = delegateContainer.modelData;
        let fallback = delegateContainer.isBrutal ? delegateContainer.brutalCream : ThemeBackend.base;
        if (!m) return fallback;
        if (m.isMatugen === true && delegateContainer.tab) {
            return toSafeColor(delegateContainer.tab.prevMatugenBase, fallback);
        }
        if (m.colors && m.colors.base !== undefined) {
            return toSafeColor(m.colors.base, fallback);
        }
        return fallback;
    }

    readonly property real bgLuminance: {
        let c = Qt.color(delegateContainer.baseC);
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
    }

    readonly property bool isLightBg: delegateContainer.bgLuminance > 0.52

    readonly property color textC: {
        if (delegateContainer.onWallpaper) return "#ffffff";
        if (delegateContainer.isBrutal) {
            return delegateContainer.isLightBg ? delegateContainer.brutalInk : "#fff8f0";
        }
        let m = delegateContainer.modelData;
        let fallback = delegateContainer.isLightBg ? "#141417" : ThemeBackend.text;
        if (m && m.isMatugen === true && delegateContainer.tab) {
            return toSafeColor(delegateContainer.tab.prevMatugenText, fallback);
        }
        if (m && m.colors && m.colors.text !== undefined) {
            return toSafeColor(m.colors.text, fallback);
        }
        return fallback;
    }

    readonly property var dotColors: {
        let m = delegateContainer.modelData;
        if (!m || !delegateContainer.tab) return [];
        let list = delegateContainer.tab.getCardDots(m);
        if (!Array.isArray(list)) return [];
        let out = [];
        for (let i = 0; i < list.length; i++) {
            out.push(toSafeColor(list[i], ThemeBackend.mauve));
        }
        return out;
    }

    implicitHeight: s(44)
    radius: tileRadius
    color: delegateContainer.baseC
    border.width: delegateContainer.isBrutal
        ? (delegateContainer.isSelected ? Math.max(delegateContainer.brutalBorder + 1, s(3)) : delegateContainer.brutalBorder)
        : 0
    border.color: delegateContainer.isBrutal
        ? (delegateContainer.isSelected ? delegateContainer.brutalYellow : delegateContainer.brutalInk)
        : "transparent"

    opacity: 1.0
    scale: (presetMouse.pressed ? 0.96 : (delegateContainer.isHovered ? 1.03 : 1.0)) * popScale

    property real flashOpacity: 0.0
    property real popScale: 1.0

    HoverHandler {
        id: delegateHover
    }

    readonly property bool isHovered: delegateHover.hovered

    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

    Loader {
        anchors.fill: parent
        active: delegateContainer.onWallpaper
        sourceComponent: Item {
            anchors.fill: parent

            Rectangle {
                id: matugenMask
                anchors.fill: parent
                radius: delegateContainer.tileRadius
                color: "black"
                visible: false
                layer.enabled: true
            }

            Item {
                id: matugenContent
                anchors.fill: parent
                visible: false
                layer.enabled: true

                Image {
                    id: matugenWall
                    anchors.fill: parent
                    source: delegateContainer.tab.isWallpaperVideo
                        ? ("file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png?rev=" + delegateContainer.tab.wallpaperRevision)
                        : ("file://" + delegateContainer.tab.currentWallpaperPath + (delegateContainer.tab.wallpaperRevision > 0 ? ("?rev=" + delegateContainer.tab.wallpaperRevision) : ""))
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    cache: true
                    sourceSize: Qt.size(Math.round(s(360)), Math.round(s(120)))
                }

                MultiEffect {
                    anchors.fill: parent
                    source: matugenWall
                    blurEnabled: true
                    blurMax: 12
                    blur: 0.5
                    colorizationColor: delegateContainer.baseC
                    colorization: 0.35
                    opacity: 0.85
                }

                Rectangle {
                    anchors.fill: parent
                    radius: delegateContainer.tileRadius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.35; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.alpha(delegateContainer.baseC, 0.55) }
                    }
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: matugenContent
                maskEnabled: true
                maskSource: matugenMask
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: delegateContainer.tileRadius
        color: delegateContainer.isBrutal ? delegateContainer.brutalYellow : delegateContainer.textC
        opacity: delegateContainer.isSelected
            ? (delegateContainer.isBrutal ? 0.22 : 0.15)
            : (delegateContainer.isHovered ? 0.08 : 0.0)
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Rectangle {
        anchors.fill: parent
        radius: delegateContainer.tileRadius
        color: "#ffffff"
        opacity: delegateContainer.flashOpacity
        PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: delegateContainer; property: "popScale"; to: 1.04; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: delegateContainer; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: presetMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            btnPopAnim.start();
            delegateContainer.flashOpacity = 0.15;
            btnFlashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx("reusables/clickbutton/click.wav");
            }
            if (delegateContainer.tab) {
                delegateContainer.tab.applyPreset(delegateContainer.modelData);
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: s(10)
        anchors.rightMargin: s(delegateContainer.modelData && delegateContainer.modelData.isCustom === true ? 6 : 10)
        spacing: s(6)

        Text {
            text: delegateContainer.modelData ? String(delegateContainer.modelData.name || "") : ""
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(11)
            font.weight: delegateContainer.isBrutal
                ? (delegateContainer.isSelected ? Font.Black : Font.Bold)
                : (delegateContainer.isSelected ? Font.Bold : Font.Medium)
            color: delegateContainer.textC
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            elide: Text.ElideRight
        }

        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: s(4)

            Repeater {
                model: delegateContainer.dotColors
                Rectangle {
                    width: s(8)
                    height: s(8)
                    radius: s(4)
                    color: modelData
                    border.width: delegateContainer.isBrutal ? 1.2 : 0
                    border.color: delegateContainer.brutalInk
                }
            }
        }

        Loader {
            active: Boolean(delegateContainer.modelData && delegateContainer.modelData.isCustom === true)
            visible: active
            Layout.alignment: Qt.AlignVCenter
            sourceComponent: DeleteButton {
                size: s(24)
                cornerRadius: delegateContainer.isBrutal ? s(6) : Math.min(ThemeBackend.borderRadius, s(6))
                iconFontSize: s(12)
                onClicked: {
                    if (delegateContainer.tab && delegateContainer.modelData) {
                        delegateContainer.tab.deleteCustomTheme(delegateContainer.modelData.name);
                    }
                }
            }
        }
    }
}