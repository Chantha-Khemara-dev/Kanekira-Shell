import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root
    implicitWidth: size
    implicitHeight: size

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
    readonly property int brutalRadius: root.brutalUi ? Math.min(root.cornerRadius, 8) : root.cornerRadius
    readonly property int brutalShadowOffset: root.brutalUi
        ? (!root.enabled ? 1 : (btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 4 : 3)))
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

    readonly property color displayTextColor: root.brutalUi ? root.brutalInk : root.textColor

    property int size: 44
    property int cornerRadius: 12

    property int iconSize: 18

    property color accentColor: ThemeBackend.blue
    property color textColor: ThemeBackend.onColor(accentColor)
    property real bgOpacity: 1.0
    property real glassShadow: 1
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    property bool action_highlight: false
    property string clickSound: "reusables/iconbutton/click.wav"

    // Opt-in misclick guard: when > 0, a press->release travel beyond
    // this many px counts as a drag slip, not a click, and is swallowed.
    // Default 0 = plain MouseArea click behavior.
    property real clickSlop: 0
    property real _clickPressX: 0
    property real _clickPressY: 0
    property bool _clickPressSeen: false
    function _clickSlopExceeded(mouse) {
        if (root.clickSlop <= 0 || !root._clickPressSeen) return false;
        return Math.hypot(mouse.x - root._clickPressX, mouse.y - root._clickPressY) > root.clickSlop;
    }

    property var paintCanvas: function(ctx, canvas) {}

    signal clicked()
    signal triggered()

    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && root.enabled

    function requestPaint() {
        iconCanvas.requestPaint()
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
        color: root.brutalInk
        scale: btnShape.scale
        opacity: (root.enabled ? 1.0 : 0.45) * root.bgOpacity
        z: -1
    }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: root.brutalUi ? root.brutalRadius : root.cornerRadius
        clip: root.brutalUi ? true : !glass.active
        border.width: root.brutalUi ? root.brutalBorder : 0
        border.color: root.brutalUi ? root.brutalInk : "transparent"
        color: root.brutalUi
            ? root.withBgOpacity(root.brutalBgColor)
            : (glass.active ? "transparent" : root.withBgOpacity(!root.enabled ? root.accentColor : (btnMa.pressed ? Qt.darker(root.accentColor, 1.12) : (root.isHoveredOrHighlighted ? ThemeBackend.stepSurface(root.accentColor, 1.12) : root.accentColor))))
        opacity: root.enabled ? (root.brutalUi ? 1.0 : 0.5) : 0.5

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        GlassFill {
            id: glass
            visible: !root.brutalUi
            anchors.fill: parent
            shadow: root.glassShadow
            press: btnMa.pressed ? 1 : (root.isHoveredOrHighlighted ? 0.25 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            radius: root.cornerRadius
            tintColor: root.accentColor
            tintAmount: (btnMa.pressed ? 0.55 : (root.isHoveredOrHighlighted ? 0.42 : 0.3)) * root.bgOpacity
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        scale: (!root.enabled ? 1.0 : (btnMa.pressed ? 1.08 : (root.isHoveredOrHighlighted ? 1.04 : 1.0))) * root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 1.1; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        Canvas {
            id: iconCanvas
            anchors.centerIn: parent
            width: root.iconSize
            height: root.iconSize

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                if (root.paintCanvas) {
                    root.paintCanvas(ctx, iconCanvas)
                }
            }

            Connections {
                target: root
                function onTextColorChanged() { iconCanvas.requestPaint() }
                function onDisplayTextColorChanged() { iconCanvas.requestPaint() }
                function onBrutalUiChanged() { iconCanvas.requestPaint() }
                function onIconSizeChanged() { iconCanvas.requestPaint() }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.brutalUi ? root.brutalRadius : root.cornerRadius
            color: root.brutalUi ? root.brutalTeal : "#ffffff"
            opacity: root.flashOpacity
            visible: !glass.active
            PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: root.enabled
            enabled: root.enabled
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