import QtQuick
import "../../"
import "../"

Item {
    id: root

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color tintColor: ThemeBackend.base
    property real tintAmount: 0.35
    property real frost: 2.2
    property real rim: 0.45
    property real saturation: 1.0
    property real thickness: -1
    property real tintStrength: 0.5
    property real shadow: 0
    property real press: 0
    property real pulse: 0
    readonly property real pad: 0

    readonly property bool isGlassFill: true
    property bool allowed: true
    property bool forceClear: false
    property int liquidOverride: -1
    property var widgetHost: null
    readonly property int inheritedLiquidOverride: widgetHost ? widgetHost.liquidOverride : -1
    readonly property int effectiveLiquidOverride: liquidOverride >= 0 ? liquidOverride : inheritedLiquidOverride
    readonly property bool hostLiquidForced: liquidOverride < 0 && inheritedLiquidOverride === 1
    property Item glassOverrideOwner: null
    readonly property int inheritedGlassLiquidOverride: glassOverrideOwner ? glassOverrideOwner.glassLiquidOverride : -1
    readonly property bool inheritedGlassOff: liquidOverride < 0 && inheritedGlassLiquidOverride === 0
    readonly property bool liquidOn: liquidOverride >= 0 ? liquidOverride === 1 : (!inheritedGlassOff && ThemeBackend.liquidGlass)
    readonly property bool macosOn: liquidOverride !== 0 && !inheritedGlassOff && ThemeBackend.macosBlur && !liquidOn
    property bool forceOpaque: false
    property bool followBackdropHover: true
    property int nestLevel: 0
    readonly property real nest: Math.min(1, nestLevel * 0.5)
    property Item backdrop: null
    property Item backdropOverride: null

    readonly property bool brutalUi: ThemeBackend.brutalUi
    readonly property bool active: !root.brutalUi && allowed && tintColor.a > 0.02 && root.visible && (root.liquidOn || root.macosOn) && width > 0 && height > 0

    // Legacy compatibility no-op (GlassFill is zero-FBO / reactive).
    function refresh(force) {}

    function findGlassOverrideOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 96) {
            if (e.glassLiquidOverride !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findWidgetHost() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.isWidgetLiquidHost === true) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    onParentChanged: {
        widgetHost = findWidgetHost();
        glassOverrideOwner = findGlassOverrideOwner();
    }

    Component.onCompleted: {
        widgetHost = findWidgetHost();
        glassOverrideOwner = findGlassOverrideOwner();
    }

    readonly property real energy: Math.max(0.0, Math.min(1.0, root.press + root.pulse))
    readonly property real baseTintAlpha: {
        const raw = root.tintAmount * root.tintStrength * root.tintColor.a;
        const scaled = root.forceOpaque
            ? Math.max(0.18, Math.min(0.68, raw * 1.15))
            : (root.forceClear
                ? Math.max(0.04, Math.min(0.32, raw * 0.55))
                : Math.max(0.08, Math.min(0.46, raw * 0.85)));
        return Math.min(0.76, scaled + root.energy * 0.14);
    }
    readonly property real rimAlpha: Math.min(0.55, (0.14 + root.rim * 0.22 + root.energy * 0.18) * (1.0 - 0.25 * root.nest))

    readonly property real _tintSpread: Math.max(root.tintColor.r, root.tintColor.g, root.tintColor.b) - Math.min(root.tintColor.r, root.tintColor.g, root.tintColor.b)
    readonly property bool _hasChromaticTint: _tintSpread > 0.10 && root.tintAmount >= 0.25
    readonly property color macosFillColor: {
        const base = ThemeBackend.macosChipColor;
        const boost = root.energy * (ThemeBackend.isLight ? 0.16 : 0.10);
        if (_hasChromaticTint) {
            const blend = Math.min(0.45, 0.18 + root.tintAmount * 0.25 + boost);
            return Qt.rgba(
                base.r * (1 - blend) + root.tintColor.r * blend,
                base.g * (1 - blend) + root.tintColor.g * blend,
                base.b * (1 - blend) + root.tintColor.b * blend,
                Math.min(0.78, base.a + blend * 0.55)
            );
        }
        return Qt.rgba(base.r, base.g, base.b, Math.min(0.85, base.a + boost));
    }
    readonly property color macosRimColor: {
        const c = ThemeBackend.macosChipBorderColor;
        const boost = root.energy * 0.18;
        return Qt.rgba(c.r, c.g, c.b, Math.min(0.95, c.a + boost));
    }

    // Zero-FBO, zero-shader glossy glass surface layered directly over the
    // enclosing panel's Liquid Glass or macOS Native Blur backdrop.
    Rectangle {
        anchors.fill: parent
        visible: root.active
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        color: root.macosOn
            ? root.macosFillColor
            : Qt.rgba(root.tintColor.r, root.tintColor.g, root.tintColor.b, root.baseTintAlpha)
        border.width: 1
        border.color: root.macosOn ? root.macosRimColor : Qt.rgba(1, 1, 1, root.rimAlpha)
        clip: true

        Rectangle {
            anchors.fill: parent
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: root.macosOn
                        ? Qt.rgba(1, 1, 1, Math.min(ThemeBackend.isLight ? 0.34 : 0.22, ThemeBackend.macosTopSheenColor.a * 0.55 + root.energy * 0.08))
                        : Qt.rgba(1, 1, 1, Math.min(0.32, 0.13 + root.rim * 0.10 + root.energy * 0.10))
                }
                GradientStop {
                    position: 0.38
                    color: root.macosOn
                        ? Qt.rgba(1, 1, 1, Math.min(ThemeBackend.isLight ? 0.14 : 0.10, ThemeBackend.macosMidSheenColor.a * 0.5 + root.energy * 0.04))
                        : Qt.rgba(1, 1, 1, Math.min(0.12, 0.03 + root.energy * 0.04))
                }
                GradientStop { position: 0.85; color: Qt.rgba(15/255, 20/255, 35/255, root.macosOn ? (ThemeBackend.isLight ? 0.03 : 0.02) : 0.03) }
                GradientStop {
                    position: 1.0
                    color: root.macosOn
                        ? Qt.rgba(1, 1, 1, Math.min(ThemeBackend.isLight ? 0.14 : 0.12, ThemeBackend.macosBottomSheenColor.a * 0.6))
                        : Qt.rgba(1, 1, 1, Math.min(0.16, 0.06 + root.rim * 0.06))
                }
            }
        }
    }
}
