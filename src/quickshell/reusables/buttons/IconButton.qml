import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root
    implicitWidth: size
    implicitHeight: size

    property int size: 44
    property int cornerRadius: 12

    property string buttonIcon: ""
    property string iconFont: ThemeBackend.iconFont
    property int iconFontSize: 18
    property int iconOffsetX: 0
    property int iconOffsetY: 0

    property color accentColor: ThemeBackend.surface0
    property color textColor: ThemeBackend.onColor(accentColor)
    property real bgOpacity: 1.0
    property real glassShadow: 1
    // Decorative icon chip (label, not a button): enabled stays false so it
    // never takes clicks/hover, but it must NOT render as a disabled button.
    // Without this, brutal mode painted every such chip "#3d352e" at 50%
    // opacity, ignoring the caller's accentColor/textColor entirely.
    property bool decorative: false
    readonly property bool visuallyEnabled: root.enabled || root.decorative
    readonly property color displayTextColor: root.decorative
        ? root.textColor
        : (root.brutalUi
            ? ((0.2126 * brutalBgColor.r + 0.7152 * brutalBgColor.g + 0.0722 * brutalBgColor.b) > 0.55 ? "#141417" : "#fff8f0")
            : (((ThemeBackend.liquidGlass || (ThemeBackend.macosBlur && !ThemeBackend.isLight)) && (0.2126 * textColor.r + 0.7152 * textColor.g + 0.0722 * textColor.b) < 0.5) ? ThemeBackend.text : textColor))

    property int brutalCfgRev: 0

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
    readonly property int brutalBorder: root.brutalUi ? 2 : 0
    readonly property int brutalRadius: root.brutalUi ? Math.min(root.cornerRadius, 4) : root.cornerRadius
    readonly property int brutalShadowOffset: root.brutalUi ? (btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 4 : 3)) : 0

    readonly property color brutalBaseSurface: {
        var a = String(root.accentColor).toLowerCase();
        if (a.indexOf("ff6b6b") !== -1) return "#ff6b6b";
        if (a.indexOf("4ecdc4") !== -1) return "#4ecdc4";
        if (a.indexOf("a370f7") !== -1) return "#a370f7";
        if (a.indexOf("fee440") !== -1) return "#fee440";
        var lum = 0.2126 * root.accentColor.r + 0.7152 * root.accentColor.g + 0.0722 * root.accentColor.b;
        return lum < 0.32 ? "#fdf6ee" : "#fff8f0";
    }

    readonly property color brutalBgColor: {
        if (root.decorative) {
            // Decorative accents are often translucent pastels (e.g.
            // Qt.alpha(accent, 0.28)) meant to blend over the cream card.
            // The brutal hard-shadow sits behind the whole chip, so a
            // translucent face would blend over black and render near-black.
            // Pre-blend over the cream card color and return opaque.
            var c = root.accentColor;
            if (c.a >= 0.999) return c;
            var bg = Qt.color("#fdf6ee");
            // Boost translucent accents so the chip keeps a visible color
            // instead of blending away to near-cream.
            var a = Math.min(1.0, c.a * 2.4);
            return Qt.rgba(c.r * a + bg.r * (1 - a),
                           c.g * a + bg.g * (1 - a),
                           c.b * a + bg.b * (1 - a), 1.0);
        }
        if (!root.enabled) return "#3d352e";
        if (btnMa.pressed) return "#ff6b6b";
        if (root.action_highlight) return "#fee440";
        if (btnMa.containsMouse) return "#a370f7";
        return root.brutalBaseSurface;
    }

    readonly property color brutalBorderColor: {
        if (!root.visuallyEnabled) return "#3d352e";
        if (root.isHoveredOrHighlighted || btnMa.pressed) return "#141417";
        return "#3d352e";
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    activeFocusOnTab: root.enabled
    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            btnMa.clicked({ button: Qt.LeftButton });
            event.accepted = true;
        }
    }

    property bool action_highlight: false
    property string clickSound: "reusables/iconbutton/click.wav"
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

    property real flashOpacity: 0.0
    property real popScale: 1.0

    readonly property bool pressed: btnMa.pressed

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.enabled

    Item {
        id: btnContainer
        anchors.fill: parent

        scale: (!root.enabled ? 1.0 : (btnMa.pressed ? 0.96 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.1; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Rectangle {
            id: brutalShadow
            visible: root.brutalUi
            anchors.fill: parent
            anchors.leftMargin: root.brutalShadowOffset
            anchors.topMargin: root.brutalShadowOffset
            anchors.rightMargin: -root.brutalShadowOffset
            anchors.bottomMargin: -root.brutalShadowOffset
            radius: root.brutalRadius
            color: "#141417"
            opacity: (root.visuallyEnabled ? 1.0 : 0.45) * root.bgOpacity
        }

        Rectangle {
            id: btnShape
            anchors.fill: parent
            radius: root.brutalUi ? root.brutalRadius : root.cornerRadius
            clip: root.brutalUi ? true : !glass.active
            border.width: root.brutalUi ? root.brutalBorder : 0
            border.color: root.brutalUi ? root.brutalBorderColor : "transparent"
            color: root.brutalUi
                ? root.brutalBgColor
                : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : (!root.visuallyEnabled ? root.accentColor : (btnMa.pressed ? Qt.darker(root.accentColor, 1.12) : (root.isHoveredOrHighlighted ? ThemeBackend.stepSurface(root.accentColor, 1.12) : root.accentColor))))
            opacity: (root.visuallyEnabled ? 1.0 : 0.5) * ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? 1.0 : root.bgOpacity)

            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on opacity { NumberAnimation { duration: 150 } }

            GlassFill {
                id: glass
                anchors.fill: parent
                allowed: !root.brutalUi && (ThemeBackend.liquidGlass || ThemeBackend.macosBlur || parent.opacity > 0.005)
                shadow: root.glassShadow
                press: btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 0.25 : 0)
                pulse: Math.min(1, root.flashOpacity * 2.5)
                Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                radius: root.brutalUi ? root.brutalRadius : root.cornerRadius
                tintColor: root.accentColor
                tintAmount: btnMa.pressed ? 0.55 : (root.isHoveredOrHighlighted ? 0.42 : 0.3)
                Behavior on tintAmount { NumberAnimation { duration: 150 } }
            }
        }

        Text {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: root.iconOffsetX
            anchors.verticalCenterOffset: root.iconOffsetY
            text: root.buttonIcon
            font.family: root.iconFont
            font.pixelSize: root.iconFontSize
            font.bold: root.brutalUi
            color: root.displayTextColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: root.visuallyEnabled ? 1.0 : 0.5
        }

        Rectangle {
            anchors.fill: parent
            radius: root.brutalUi ? root.brutalRadius : root.cornerRadius
            color: root.brutalUi ? "#4ecdc4" : "#ffffff"
            opacity: root.flashOpacity
            visible: !glass.active && root.flashOpacity > 0.001
            PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: root.enabled
            enabled: root.enabled
            acceptedButtons: root.acceptedButtons
            cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

            onPressed: (mouse) => {
                root._clickPressSeen = true;
                root._clickPressX = mouse.x;
                root._clickPressY = mouse.y;
            }

            onClicked: (mouse) => {
                if (!root.enabled) return;
                if (root._clickSlopExceeded(mouse)) { root._clickPressSeen = false; return; }
                root._clickPressSeen = false;
                if (mouse.button === Qt.RightButton) {
                    root.rightClicked();
                    return;
                }
                btnPopAnim.start();
                root.flashOpacity = 0.4;
                btnFlashAnim.start();
                if (typeof Sounds !== "undefined") {
                    Sounds.playSfx(root.clickSound);
                }
                root.clicked();
                root.triggered();
            }
        }
    }
}