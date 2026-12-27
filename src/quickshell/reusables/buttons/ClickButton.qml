import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    function _readBrutalFlag(rev) {
        var _ = rev;
        if (typeof Config === "undefined" || !Config) return false;
        var opts = Config.options;
        var raw;
        if (opts) {
            var gVal = (opts.general && opts.general.brutalUi !== undefined) ? opts.general.brutalUi : undefined;
            var tVal = (opts.theme && opts.theme.brutalUi !== undefined) ? opts.theme.brutalUi : undefined;
            raw = (gVal !== undefined) ? gVal : tVal;
        }
        if (raw === undefined && typeof Config.getSetting === "function") {
            var gen = Config.getSetting("general", {}) || {};
            var thm = Config.getSetting("theme", {}) || {};
            raw = (gen.brutalUi !== undefined) ? gen.brutalUi : thm.brutalUi;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = false; }
        }
        return Boolean(raw);
    }

    readonly property bool brutalUi: _readBrutalFlag(root.brutalCfgRev)
    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: root.brutalUi ? 2 : 0
    readonly property int brutalShadowOffset: root.brutalUi
        ? ((btnMa.pressed && root.enabled) ? 1 : (root.isHoveredOrHighlighted ? 4 : 3))
        : 0

    readonly property color brutalBaseSurface: {
        var a = String(root.accentColor).toLowerCase();
        if (a.indexOf("ff6b6b") !== -1) return root.brutalCoral;
        if (a.indexOf("4ecdc4") !== -1) return root.brutalTeal;
        if (a.indexOf("a370f7") !== -1) return root.brutalPurple;
        if (a.indexOf("fee440") !== -1) return root.brutalYellow;
        return root.brutalCreamAlt;
    }

    readonly property color brutalBgColor: {
        if (!root.enabled) return root.brutalCreamAlt;
        if (btnMa.pressed) return root.brutalCoral;
        if (root.action_highlight) return root.brutalYellow;
        if (btnMa.containsMouse) return root.brutalYellow;
        return root.brutalBaseSurface;
    }

    property int horizontalPadding: 12
    property int cornerRadius: 10
    readonly property real effectiveRadius: root.brutalUi ? Math.min(root.cornerRadius, 8) : root.cornerRadius

    property string buttonText: ""
    property string subText: ""
    property string buttonIcon: ""
    property string iconFont: ThemeBackend.iconFont
    property int iconFontSize: 15
    property int textFontSize: 12

    property int maxTextWidth: 0
    property int maxWidth: 0
    property int contentAlignment: Qt.AlignHCenter

    readonly property bool hasContent: root.buttonText !== "" || root.subText !== "" || root.buttonIcon !== ""
    property real rawTextWidth: contentLoader.item ? contentLoader.item.rawTextWidth : 0
    property real boundedTextWidth: root.maxTextWidth > 0 ? Math.min(rawTextWidth, root.maxTextWidth) : rawTextWidth

    property real calculatedContentWidth: contentLoader.item ? contentLoader.item.calculatedContentWidth : 0

    property real desiredWidth: calculatedContentWidth + horizontalPadding * 2
    implicitWidth: root.maxWidth > 0 ? Math.min(desiredWidth, root.maxWidth) : desiredWidth
    implicitHeight: 30

    property real availableTextWidth: contentLoader.item ? contentLoader.item.availableTextWidth : Math.max(0, root.width - (root.horizontalPadding * 2))

    property color accentColor: ThemeBackend.surface0
    property color textColor: ThemeBackend.text

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            btnMa.clicked({ button: Qt.LeftButton });
            event.accepted = true;
        }
    }

    property bool action_highlight: false
    property string clickSound: "reusables/clickbutton/click.wav"
    property int acceptedButtons: Qt.LeftButton

    // Opt-in misclick guard: when > 0, a press->release travel beyond
    // this many px counts as a drag slip, not a click, and is swallowed.
    // Keyboard activation (no recorded press) always passes.
    // Default 0 = plain MouseArea click behavior.
    property real clickSlop: 0
    property real _clickPressX: 0
    property real _clickPressY: 0
    property bool _clickPressSeen: false
    function _clickSlopExceeded(mouse) {
        if (root.clickSlop <= 0 || !root._clickPressSeen) return false;
        return Math.hypot(mouse.x - root._clickPressX, mouse.y - root._clickPressY) > root.clickSlop;
    }

    signal clicked()
    signal rightClicked()
    signal triggered()
    signal wheel(var wheel)

    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: btnMa.containsMouse || root.action_highlight

    property real bgOpacity: 1.0
    property real glassTintScale: 1.0
    readonly property color displayTextColor: root.brutalUi
        ? root.brutalInk
        : ((glass.active && (0.2126 * textColor.r + 0.7152 * textColor.g + 0.0722 * textColor.b) < 0.5) ? ThemeBackend.text : textColor)
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    Rectangle {
        id: brutalShadow
        visible: root.brutalUi
        anchors.fill: parent
        anchors.leftMargin: root.brutalShadowOffset
        anchors.topMargin: root.brutalShadowOffset
        anchors.rightMargin: -root.brutalShadowOffset
        anchors.bottomMargin: -root.brutalShadowOffset
        radius: root.effectiveRadius
        color: root.brutalInk
        scale: btnShape.scale
        opacity: (root.enabled ? 1.0 : 0.45) * root.bgOpacity
        z: -1
    }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: root.effectiveRadius
        clip: root.brutalUi ? true : !glass.active
        border.width: root.brutalUi ? root.brutalBorder : 0
        border.color: root.brutalUi ? root.brutalInk : "transparent"
        color: root.brutalUi
            ? root.withBgOpacity(root.brutalBgColor)
            : (glass.active ? "transparent" : root.withBgOpacity((btnMa.pressed && root.enabled) ? Qt.darker(root.accentColor, 1.28) : (root.isHoveredOrHighlighted ? Qt.darker(root.accentColor, 1.14) : root.accentColor)))
        opacity: root.enabled ? 1.0 : 0.65

        GlassFill {
            id: glass
            visible: !root.brutalUi
            anchors.fill: parent
            shadow: 1
            press: (btnMa.pressed && root.enabled) ? 1 : (root.isHoveredOrHighlighted ? 0.25 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            radius: root.effectiveRadius
            tintColor: root.accentColor
            tintAmount: ((btnMa.pressed && root.enabled) ? 0.55 : (root.isHoveredOrHighlighted ? 0.42 : 0.3)) * root.bgOpacity * root.glassTintScale
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        scale: ((btnMa.pressed && root.enabled) ? 0.985 : (root.isHoveredOrHighlighted ? 1.015 : 1.0)) * root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.015; duration: 100; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Loader {
            id: contentLoader
            anchors.fill: parent
            active: root.hasContent
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    readonly property real rawTextWidth: Math.max(mainLabel.visible ? mainLabel.implicitWidth : 0, subLabel.visible ? subLabel.implicitWidth : 0)
                    readonly property real calculatedContentWidth: (iconLabel.visible ? iconLabel.implicitWidth : 0)
                                                                 + (iconLabel.visible && textCol.visible ? mainRow.spacing : 0)
                                                                 + (textCol.visible ? root.boundedTextWidth : 0)
                    readonly property real availableTextWidth: Math.max(0, root.width - (root.horizontalPadding * 2) - (iconLabel.visible ? (iconLabel.implicitWidth + mainRow.spacing) : 0))

                    RowLayout {
                        id: mainRow
                        layoutDirection: I18n.layoutDirection
                        x: {
                            if (root.contentAlignment === Qt.AlignHCenter) {
                                return Math.round((parent.width - width) / 2);
                            }
                            let alignLeft = (root.contentAlignment === Qt.AlignLeft && !I18n.rtl) || (root.contentAlignment === Qt.AlignRight && I18n.rtl);
                            return alignLeft ? root.horizontalPadding : (parent.width - width - root.horizontalPadding);
                        }
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            id: iconLabel
                            visible: root.buttonIcon !== ""
                            text: root.buttonIcon
                            font.family: root.iconFont
                            font.pixelSize: root.iconFontSize
                            font.bold: root.brutalUi
                            color: root.displayTextColor
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            id: textCol
                            visible: root.buttonText !== "" || root.subText !== ""
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            Text {
                                id: mainLabel
                                visible: root.buttonText !== ""
                                text: root.buttonText
                                font.family: ThemeBackend.fontFamily
                                font.weight: root.brutalUi ? Font.Black : Font.Bold
                                font.pixelSize: root.textFontSize
                                color: root.displayTextColor
                                horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.ceil(root.maxTextWidth > 0 ? Math.min(root.maxTextWidth, root.availableTextWidth) : root.availableTextWidth) + 2
                            }

                            Text {
                                id: subLabel
                                visible: root.subText !== ""
                                text: root.subText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(10, root.textFontSize - 6)
                                font.weight: root.brutalUi ? Font.Bold : Font.Normal
                                color: root.brutalUi ? root.brutalInkSub : root.displayTextColor
                                horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                                opacity: root.brutalUi ? 0.9 : 0.75
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.ceil(root.maxTextWidth > 0 ? Math.min(root.maxTextWidth, root.availableTextWidth) : root.availableTextWidth) + 2
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.effectiveRadius
            color: root.brutalUi ? root.brutalTeal : "#ffffff"
            opacity: root.flashOpacity
            visible: !glass.active && root.flashOpacity > 0.001
            PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
        }
    }

    MouseArea {
        id: btnMa
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.acceptedButtons
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        onPressed: (mouse) => {
            root._clickPressSeen = true;
            root._clickPressX = mouse.x;
            root._clickPressY = mouse.y;
        }

        onClicked: mouse => {
            if (!root.enabled) return;
            if (root._clickSlopExceeded(mouse)) { root._clickPressSeen = false; return; }
            root._clickPressSeen = false;
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            btnPopAnim.start();
            root.flashOpacity = 0.15;
            btnFlashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx(root.clickSound);
            }
            root.clicked();
            root.triggered();
        }

        onWheel: wheel => {
            wheel.accepted = false;
            if (!root.enabled) return;
            root.wheel(wheel);
        }
    }
}