import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    property string weatherIcon: Weather.currentIcon
    property string weatherTemp: {
        if (!isVertical) return Weather.currentTempFormatted;
        let raw = Weather.currentTemp !== "" ? Weather.currentTemp : Weather.currentTempFormatted;
        if (!raw || raw === "") return "--°";
        let intPart = raw.split(".")[0].replace(/[^\d-]/g, "");
        return (intPart !== "" ? intPart : "--") + "°";
    }
    property string weatherHex: Weather.currentHex
    property bool isWeatherLoading: Weather.isLoading || !Weather.isReady

    readonly property string weatherStyle: String(readSetting("weatherStyle", "", "default"))
    readonly property bool isChristmas: weatherStyle === "christmas"
    readonly property bool isBrutal: weatherStyle === "brutal"
    readonly property bool isPillStyle: weatherStyle === "pill"
    readonly property bool isOutlineStyle: weatherStyle === "outline"
    readonly property bool isStandardFlow: !isBrutal && !isPillStyle && !isOutlineStyle

    readonly property bool showIcon: Boolean(readSetting("weatherShowIcon", "", true))
    readonly property bool iconShown: showIcon && !isWeatherLoading && weatherIcon !== ""

    readonly property bool animateDecor: isChristmas && visible && moduleActive && (!barWindow || barWindow.isStartupReady === undefined || Boolean(barWindow.isStartupReady))
    readonly property bool showHolly: isChristmas && !isVertical && !isCompact && !isWeatherLoading
    readonly property real decorU: s(10) / 10 * (isCompact ? 0.86 : 1)

    readonly property color inkColor: "#141417"
    readonly property color rawWeatherColor: (root.weatherHex && root.weatherHex.length >= 4) ? root.weatherHex : "#4ecdc4"
    readonly property color pastelWeatherColor: Qt.tint("#ffffff", Qt.alpha(rawWeatherColor, 0.55))

    property real lengthPadding: isVertical ? s(isCompact ? 10 : 12) : s(isCompact ? 12 : 14)
    property real chipOuterPadding: s(isCompact ? 2 : 3)

    property real targetLength: {
        if (isBrutal) return (isVertical ? brutalChip.implicitHeight : brutalChip.implicitWidth) + (chipOuterPadding * 2);
        if (isPillStyle || isOutlineStyle) return (isVertical ? weatherBadge.implicitHeight : weatherBadge.implicitWidth) + (chipOuterPadding * 2);
        return (isVertical ? weatherLayout.implicitHeight : weatherLayout.implicitWidth) + (lengthPadding * 2);
    }

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    MouseArea {
        id: bgMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            root.togglePanel("calendar");
        }
    }

    component GradientText: Item {
        id: gradText
        property alias text: label.text
        property alias font: label.font
        property color fromColor: ThemeBackend.text
        property color toColor: ThemeBackend.blue
        implicitWidth: label.implicitWidth
        implicitHeight: label.implicitHeight

        Text {
            id: label
            width: gradText.width
            height: gradText.height
            color: "white"
            visible: false
            layer.enabled: true
        }

        Rectangle {
            id: gradFill
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.15; color: gradText.fromColor }
                GradientStop { position: 1.0; color: gradText.toColor }
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: gradFill
            maskEnabled: true
            maskSource: label
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    ShaderEffect {
        id: snowLayer
        anchors.fill: parent
        visible: root.isChristmas && root.isStandardFlow && snowTimeline.running

        FestiveTimeline {
            id: snowTimeline
            running: root.isChristmas && root.isStandardFlow && root.animateDecor && snowLayer.height > 0
        }

        property vector2d itemSize: Qt.vector2d(width, height)
        property real time: snowTimeline.elapsed
        property real count: 4
        property real swayAmp: root.decorU * 1.5
        property real flakeOpacity: 0.75
        property vector4d laneX: Qt.vector4d(0.12, 0.88, 0.38, 0.66)
        property vector4d sizes: Qt.vector4d(root.decorU * 3.6, root.decorU * 4.4, root.decorU * 3.6, root.decorU * 4.4)
        property vector4d fallDur: Qt.vector4d(5.6, 6.4, 7.2, 8.0)
        property vector4d delays: Qt.vector4d(0, 1.5, 3.0, 4.5)
        property vector4d swayDur: Qt.vector4d(1.4, 1.75, 2.1, 2.45)
        property vector4d rotDur: Qt.vector4d(9, 11, 13, 15)

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_snowfall.frag.qsb"
    }

    // Default & Christmas layout
    Item {
        id: topArea
        anchors.fill: parent
        visible: root.isStandardFlow

        AxisFlow {
            id: weatherLayout
            vertical: root.isVertical
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            anchors.centerIn: parent
            spacing: root.isVertical ? root.s(root.isCompact ? 2 : 3) : root.s(root.isCompact ? 6 : 8)

            LoaderIcon {
                id: weatherLoader
                width: root.isVertical ? root.s(root.isCompact ? 18 : 20) : root.s(root.isCompact ? 20 : 22)
                height: width
                accentColor: ThemeBackend.mauve
                running: root.isWeatherLoading && root.isStandardFlow
                visible: root.isWeatherLoading
            }

            Text {
                id: iconText
                text: root.weatherIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 16 : 18) : root.s(root.isCompact ? 18 : 20)
                color: Qt.tint(root.weatherHex, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, root.isCompact ? 0.3 : 0.4))
                visible: root.iconShown
            }

            GradientText {
                id: tempText
                text: root.weatherTemp
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 11 : 12) : root.s(root.isCompact ? 14 : 15)
                font.weight: Font.Black
                toColor: root.isChristmas ? Qt.lighter(ThemeBackend.blue, 1.12) : ThemeBackend.blue
                visible: !root.isWeatherLoading
            }

            FestiveHolly {
                u: root.decorU * 0.5
                mirrored: true
                leafColor: Festive.green
                berryColor: Festive.red
                visible: root.showHolly

                FestiveBulb {
                    u: root.decorU * 0.7
                    x: parent.width * 0.62
                    y: parent.height * 0.5
                    bulbColor: Festive.blue
                    period: 1100
                    running: root.animateDecor && root.showHolly
                }
            }
        }

        SantaHat {
            readonly property Item perch: root.iconShown ? iconText : tempText
            readonly property point perchPos: {
                let _x = weatherLayout.x + perch.x;
                let _y = weatherLayout.y + perch.y;
                return Qt.point(_x, _y);
            }
            u: root.decorU * (root.iconShown ? 0.42 : 0.36)
            visible: root.isChristmas && !root.isWeatherLoading && perch.visible
            swaying: root.animateDecor
            baseRotation: 14
            x: perchPos.x + perch.width * 0.3 - width * 0.3
            y: perchPos.y - height + root.decorU * (root.iconShown ? 5 : 4)
        }
    }

    // Pill & Outline styles
    Item {
        id: weatherBadge
        visible: root.isPillStyle || root.isOutlineStyle
        anchors.centerIn: parent

        readonly property real hPad: root.s(root.isCompact ? 8 : 10)
        readonly property real vPad: root.s(root.isCompact ? 3 : 4)
        readonly property real gapW: root.s(root.isCompact ? 4 : 5)
        readonly property real badgeRadius: root.isPillStyle ? (plateH / 2) : Math.max(4, ThemeBackend.borderRadius - root.s(2))

        readonly property color badgeColor: root.isPillStyle
            ? (bgMouse.containsMouse ? Qt.lighter(root.pastelWeatherColor, 1.06) : root.pastelWeatherColor)
            : (bgMouse.containsMouse ? Qt.alpha(root.pastelWeatherColor, 0.22) : Qt.alpha(ThemeBackend.surface0, 0.55))
        readonly property color badgeBorder: root.isPillStyle
            ? "transparent"
            : (bgMouse.containsMouse ? Qt.lighter(root.pastelWeatherColor, 1.15) : root.pastelWeatherColor)
        readonly property color badgeFg: root.isPillStyle ? root.inkColor : ThemeBackend.text

        TextMetrics {
            id: badgeTempMetrics
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.isVertical ? root.s(root.isCompact ? 9.5 : 10.5) : root.s(root.isCompact ? 11.5 : 12.5)
            font.weight: Font.Black
            text: root.weatherTemp
        }

        readonly property real plateW: root.isVertical
            ? root.s(root.isCompact ? 24 : 27)
            : (root.isWeatherLoading
                ? root.s(root.isCompact ? 28 : 32)
                : Math.max(root.s(root.isCompact ? 34 : 38), hPad * 2 + (root.iconShown ? root.s(15) + gapW : 0) + Math.ceil(badgeTempMetrics.advanceWidth)))
        readonly property real plateH: root.isVertical
            ? (root.isWeatherLoading
                ? root.s(root.isCompact ? 24 : 26)
                : ((root.iconShown ? root.s(15) + vPad : 0) + root.s(15) + vPad * 2))
            : root.s(root.isCompact ? 24 : 27)

        implicitWidth: plateW
        implicitHeight: plateH
        width: implicitWidth
        height: implicitHeight
        scale: bgMouse.pressed ? 0.95 : (bgMouse.containsMouse ? 1.02 : 1.0)
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: weatherBadge.badgeRadius
            color: weatherBadge.badgeColor
            border.width: root.isOutlineStyle ? 1.5 : 0
            border.color: weatherBadge.badgeBorder
            Behavior on color { ColorAnimation { duration: 130 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }
        }

        LoaderIcon {
            anchors.centerIn: parent
            width: root.s(root.isCompact ? 15 : 17)
            height: width
            accentColor: weatherBadge.badgeFg
            running: root.isWeatherLoading && (root.isPillStyle || root.isOutlineStyle)
            visible: root.isWeatherLoading
        }

        GridLayout {
            visible: !root.isWeatherLoading
            anchors.centerIn: parent
            columns: root.isVertical ? 1 : 2
            columnSpacing: weatherBadge.gapW
            rowSpacing: root.s(2)

            Text {
                visible: root.iconShown
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                text: root.weatherIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 13 : 14) : root.s(root.isCompact ? 13.5 : 15)
                color: weatherBadge.badgeFg
            }

            Text {
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                text: root.weatherTemp
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.isVertical ? root.s(root.isCompact ? 9.5 : 10.5) : root.s(root.isCompact ? 11.5 : 12.5)
                font.weight: Font.Black
                color: weatherBadge.badgeFg
            }
        }
    }

    // Neo-Brutalism segmented card: [ icon | temp ] (same style as the clock)
    Item {
        id: brutalChip
        visible: root.isBrutal
        anchors.centerIn: parent

        readonly property color ink: "#1a1a1a"
        readonly property color cream: "#fff8f0"
        readonly property color hoverFill: "#ffe66d"
        readonly property string uiFont: Qt.fontFamilies().indexOf("Space Grotesk") >= 0
            ? "Space Grotesk" : ThemeBackend.fontFamily

        readonly property int borderSize: Math.max(2, Math.round(root.s(2)))
        readonly property int shadowOffset: Math.max(2, Math.round(root.s(root.isCompact ? 2 : 3)))
        readonly property int liftSpace: 1
        readonly property int cornerRadius: Math.round(root.s(root.isCompact ? 7 : 9))
        readonly property int inner: Math.max(1, cornerRadius - borderSize)
        readonly property int hPad: Math.round(root.s(root.isCompact ? 8 : 10))
        readonly property int segH: Math.round(root.s(root.isCompact ? 24 : 28)) - borderSize * 2
        readonly property int vSegW: Math.max(
            Math.round(root.s(root.isCompact ? 28 : 32)),
            Math.ceil(brutalTemp.implicitWidth) + Math.round(root.s(8)))

        readonly property real plateW: brutalGrid.implicitWidth + borderSize * 2
        readonly property real plateH: brutalGrid.implicitHeight + borderSize * 2

        implicitWidth: plateW + shadowOffset + liftSpace
        implicitHeight: plateH + shadowOffset + liftSpace
        width: implicitWidth
        height: implicitHeight

        readonly property int plateShift: bgMouse.pressed
            ? (liftSpace + shadowOffset)
            : (bgMouse.containsMouse ? 0 : liftSpace)

        // Hard drop shadow (គ្មាន Blur)
        Rectangle {
            x: brutalChip.liftSpace + brutalChip.shadowOffset
            y: brutalChip.liftSpace + brutalChip.shadowOffset
            width: brutalChip.plateW
            height: brutalChip.plateH
            radius: brutalChip.cornerRadius
            color: brutalChip.ink
        }

        // Black plate = border + divider
        Rectangle {
            x: brutalChip.plateShift
            y: brutalChip.plateShift
            width: brutalChip.plateW
            height: brutalChip.plateH
            radius: brutalChip.cornerRadius
            color: brutalChip.ink

            Behavior on x { NumberAnimation { duration: bgMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: bgMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

            Grid {
                id: brutalGrid
                x: brutalChip.borderSize
                y: brutalChip.borderSize
                columns: root.isVertical ? 1 : 2
                spacing: brutalChip.borderSize

                // Icon tile, colored by the weather
                Rectangle {
                    visible: root.iconShown
                    width: root.isVertical ? brutalChip.vSegW : brutalChip.segH + Math.round(root.s(4))
                    height: brutalChip.segH
                    color: root.pastelWeatherColor
                    topLeftRadius: brutalChip.inner
                    topRightRadius: root.isVertical ? brutalChip.inner : 0
                    bottomLeftRadius: root.isVertical ? 0 : brutalChip.inner

                    Text {
                        anchors.centerIn: parent
                        text: root.weatherIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Math.round(root.s(root.isCompact ? 14 : 16))
                        color: brutalChip.ink
                    }
                }

                // Temperature (or loader)
                Rectangle {
                    width: root.isVertical
                        ? brutalChip.vSegW
                        : Math.max(Math.round(root.s(root.isCompact ? 32 : 36)),
                                   Math.ceil(brutalTemp.implicitWidth) + brutalChip.hPad * 2)
                    height: brutalChip.segH
                    color: bgMouse.containsMouse ? brutalChip.hoverFill : brutalChip.cream
                    topLeftRadius: root.iconShown ? 0 : brutalChip.inner
                    topRightRadius: (root.isVertical && root.iconShown) ? 0 : brutalChip.inner
                    bottomLeftRadius: (!root.isVertical && root.iconShown) ? 0 : brutalChip.inner
                    bottomRightRadius: brutalChip.inner

                    Behavior on color { ColorAnimation { duration: 130 } }

                    LoaderIcon {
                        anchors.centerIn: parent
                        width: Math.round(root.s(root.isCompact ? 15 : 17))
                        height: width
                        accentColor: brutalChip.ink
                        running: root.isWeatherLoading && root.isBrutal
                        visible: root.isWeatherLoading
                    }

                    Text {
                        id: brutalTemp
                        visible: !root.isWeatherLoading
                        anchors.centerIn: parent
                        text: root.weatherTemp
                        font.family: brutalChip.uiFont
                        font.pixelSize: Math.round(root.s(root.isVertical
                            ? (root.isCompact ? 10 : 11)
                            : (root.isCompact ? 12 : 14)))
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                        color: brutalChip.ink
                    }
                }
            }
        }
    }
}
