import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

Item {
    id: root
    property var module: null
    property var widget: module

    readonly property var activeTarget: widget || module

    property string orientation: activeTarget && activeTarget.orientation !== undefined ? activeTarget.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property bool isCompact: activeTarget ? Boolean(activeTarget.isCompact) : false
    readonly property var barWindow: activeTarget ? activeTarget.barWindow : null
    readonly property bool isPreview: activeTarget ? Boolean(activeTarget.isPreview) : false
    readonly property bool showLayout: (barWindow && !isPreview) ? Boolean(barWindow.isStartupReady) : true
    readonly property real barOpacity: ThemeBackend.elementOpacity

    function s(val) {
        if (barWindow && typeof barWindow.cs === "function") return barWindow.cs(val);
        if (activeTarget && typeof activeTarget.s === "function") return activeTarget.s(val);
        return val;
    }

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() { root.configRevision++; }
        function onRawSettingsChanged() { root.configRevision++; }
    }

    property string menuStyle: {
        if (widget && widget !== root && widget.menuStyle !== undefined) return widget.menuStyle;
        if (module && module.variant) return String(module.variant);
        if (module && module.menuStyle !== undefined) return module.menuStyle;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.menuStyle) return Config.rawSettings.bar.menuStyle;
        return "button";
    }

    property var menuItems: {
        if (widget && widget !== root && widget.menuItems !== undefined) return widget.menuItems;
        let dummy = configRevision;
        let bs = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : {};
        return BarModuleRegistry.menuItemsFromSettings(bs);
    }

    readonly property bool showCaffeine: menuItems.indexOf("caffeine") !== -1
    readonly property bool iconOnly: menuStyle === "icon"
    readonly property bool xmas: menuStyle === "christmas"
    readonly property bool brutal: menuStyle === "brutal"
    readonly property real px: s(10) / 10
    readonly property bool decorActive: showLayout && (!module || module.moduleActive !== false)

    // Neo-Brutalism palette per action button
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property var brutalItemColors: ({
        "sidebar": "#a370f7",
        "settings": "#7da6e8",
        "launcher": "#ff6b6b",
        "nightlight": "#fee440",
        "caffeine": "#f4b998",
        "shuffle": "#4ecdc4"
    })

    function brutalColorFor(id) {
        return brutalItemColors[id] || "#ffe97d";
    }

    readonly property var helpButton: {
        let dummy = menuRepeater.count;
        let found = null;
        for (let i = 0; i < menuRepeater.count; i++) {
            let it = menuRepeater.itemAt(i);
            if (!it) continue;
            if (it.itemId === "settings") return it;
            if (!found && it.itemId === "launcher") found = it;
        }
        return found || menuRepeater.itemAt(0);
    }

    property bool nightLightActive: {
        let dummy = configRevision;
        return (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") ? Gamma.isAnyEnabled() : false;
    }

    property bool caffeineActive: {
        let dummy = configRevision;
        let idleObj = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.idle) ? Config.rawSettings.idle : null;
        if (!idleObj || !idleObj.manualInhibit) return false;
        let endTime = Number(idleObj.caffeineEndTime) || 0;
        return endTime <= 0 || endTime > Date.now();
    }

    Connections {
        target: (typeof Gamma !== "undefined") ? Gamma : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.configRevision++; }
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.showCaffeine && root.caffeineActive && !root.isPreview
        onTriggered: {
            let idleObj = Config.getSetting("idle", {}) || {};
            let endTime = Number(idleObj.caffeineEndTime) || 0;
            if (endTime > 0 && endTime <= Date.now()) root.setCaffeine(false);
        }
    }

    function toggleNightLight() {
        if (typeof Gamma === "undefined" || typeof Gamma.setEnabled !== "function") return;
        let target = (typeof Gamma.isAnyEnabled === "function") ? !Gamma.isAnyEnabled() : !root.nightLightActive;
        Gamma.setEnabled("", target);
    }

    function shuffleWallpaper(btn) {
        let scr = barWindow ? barWindow.screen : null;
        let transition = "circle";
        if (btn && scr && scr.width > 0 && scr.height > 0) {
            let pt = btn.mapToItem(null, btn.width / 2, btn.height / 2);
            let pos = barWindow.barPosition;
            let x = pt.x + (pos === "right" ? scr.width - barWindow.width : 0);
            let y = pt.y + (pos === "bottom" ? scr.height - barWindow.height : 0);
            transition = "circle:" + Math.max(0, Math.min(1, x / scr.width)) + ":" + Math.max(0, Math.min(1, y / scr.height));
        }
        Wallpaper.shuffle(scr && scr.name ? scr.name : "", transition);
    }

    function setCaffeine(enabled) {
        let now = Date.now();
        let idleObj = Object.assign({}, Config.getSetting("idle", {}));
        idleObj.manualInhibit = enabled;
        idleObj.caffeineStartTime = enabled ? now : 0;
        idleObj.caffeineEndTime = 0;
        Config.setSetting("idle", idleObj);
    }

    readonly property int menuCount: menuItems ? menuItems.length : 0
    readonly property real btnSpacing: brutal ? s(isCompact ? 3 : 4) : s(isCompact ? 2 : 4)
    readonly property real buttonsLength: menuCount > 0
        ? menuCount * (isVertical ? s(isCompact ? 28 : 30) : s(isCompact ? 30 : 32)) + (menuCount - 1) * btnSpacing
        : 0
    property real targetLength: (!module || module.moduleActive) ? (buttonsLength + s(isCompact ? 6 : 8)) : 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : s(isCompact ? 28 : 30)

    component MenuButton: Item {
        id: menuBtn
        property string glyph: ""
        property bool active: false
        property color activeColor: ThemeBackend.peach
        property int glyphYOffset: 0
        property int slot: 0
        property string slotId: ""
        signal clicked()

        width: root.isVertical ? root.s(root.isCompact ? 28 : 30) : root.s(root.isCompact ? 30 : 32)
        height: root.s(root.isCompact ? 28 : 30)

        opacity: (root.isVertical || root.showLayout) ? 1.0 : 0.0
        transform: Translate {
            y: (root.isVertical || root.showLayout) ? 0 : root.s(15)
            Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        IconButton {
            anchors.fill: parent
            visible: !root.iconOnly && !root.xmas && !root.brutal
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - root.s(2))
            buttonIcon: menuBtn.glyph
            iconOffsetY: menuBtn.glyphYOffset
            iconFontSize: root.s(root.isCompact ? 14 : 15)
            accentColor: menuBtn.active ? menuBtn.activeColor : ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact ? 1.18 : 1.0)
            bgOpacity: menuBtn.active ? 1.0 : root.barOpacity
            textColor: menuBtn.active ? ThemeBackend.onColor(menuBtn.activeColor) : (isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2))
            onClicked: menuBtn.clicked()
        }

        // Neo-Brutalism tactile sticker button
        Item {
            id: brutalBody
            anchors.fill: parent
            visible: root.brutal

            readonly property bool hot: brutalMouse.containsMouse
            readonly property bool pressedNow: brutalMouse.pressed
            readonly property real shadowOffset: Math.max(2, Math.round(root.s(root.isCompact ? 2 : 2.5)))
            readonly property real liftSpace: 1
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real borderSize: Math.max(1.6, root.s(2))
            readonly property real cornerRadius: root.s(root.isCompact ? 5.5 : 6.5)

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: pressedNow
                ? (liftSpace + shadowOffset)
                : ((hot || menuBtn.active) ? 0 : liftSpace)

            readonly property color itemPastel: root.brutalColorFor(menuBtn.slotId)
            readonly property color fillCol: menuBtn.active
                ? (hot ? Qt.lighter(itemPastel, 1.07) : itemPastel)
                : (hot ? itemPastel : root.brutalCream)
            readonly property color bevelCol: (menuBtn.active || hot)
                ? Qt.darker(itemPastel, 1.18)
                : "#e5d8c8"

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                x: brutalBody.liftSpace + brutalBody.shadowOffset
                y: brutalBody.liftSpace + brutalBody.shadowOffset
                width: brutalBody.plateW
                height: brutalBody.plateH
                radius: brutalBody.cornerRadius
                color: root.brutalInk
            }

            // Main tactile sticker plate
            Rectangle {
                x: brutalBody.plateShift
                y: brutalBody.plateShift
                width: brutalBody.plateW
                height: brutalBody.plateH
                radius: brutalBody.cornerRadius
                color: brutalBody.fillCol
                border.width: brutalBody.borderSize
                border.color: root.brutalInk

                Behavior on x { NumberAnimation { duration: brutalBody.pressedNow ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalBody.pressedNow ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }

                // Flat keycap bottom bevel
                Rectangle {
                    visible: !brutalBody.pressedNow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: brutalBody.borderSize + 2
                    anchors.rightMargin: brutalBody.borderSize + 2
                    anchors.bottomMargin: brutalBody.borderSize
                    height: 2
                    radius: 1
                    color: brutalBody.bevelCol
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: menuBtn.glyphYOffset + (brutalBody.pressedNow ? 0 : -0.5)
                    text: menuBtn.glyph
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(root.isCompact ? 13 : 14)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: root.brutalInk
                }
            }

            MouseArea {
                id: brutalMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                    menuBtn.clicked();
                }
            }
        }

        Item {
            id: xmasBody
            anchors.fill: parent
            visible: root.xmas

            readonly property bool hot: xmasMouse.containsMouse
            readonly property bool pressedNow: xmasMouse.pressed
            readonly property real d: root.s(root.isCompact ? 19 : 21)
            readonly property real stackH: root.s(5.5) + d
            readonly property var palette: [Festive.red, Festive.green, Festive.blue, Qt.hsva(0.07, 0.85, 0.9, 1.0)]
            readonly property bool brewing: menuBtn.active && menuBtn.slotId === "caffeine"
            readonly property bool glowing: menuBtn.active && menuBtn.slotId !== "caffeine"
            readonly property color baseColor: brewing ? "#7a4524" : (menuBtn.active ? Festive.gold : palette[Math.max(0, BarModuleRegistry.menuItemIds.indexOf(menuBtn.slotId)) % palette.length])
            readonly property color ballColor: pressedNow ? Qt.darker(baseColor, 1.2) : (hot ? Qt.lighter(baseColor, 1.12) : baseColor)

            scale: pressedNow ? 0.93 : (hot ? 1.07 : 1.0)
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

            Item {
                id: swing
                width: parent.width
                height: xmasBody.stackH
                y: (parent.height - height) / 2 - root.s(1.5)
                transformOrigin: Item.Top
                readonly property real sway: Festive.sequence(swayTimeline.elapsed * 1000, 0, [
                    [null, (menuBtn.slot % 4) * 350],
                    [1, 1800, 1],
                    [-1, 1800, 1]
                ])
                rotation: sway * 3
                FestiveTimeline {
                    id: swayTimeline
                    running: root.decorActive && menuBtn.visible && root.xmas
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.s(0.5)
                    width: root.s(5)
                    height: root.s(4.5)
                    radius: width / 2
                    color: "transparent"
                    border.width: Math.max(1, root.px * 0.9)
                    border.color: Qt.darker(Festive.gold, 1.25)
                }

                Rectangle {
                    id: halo
                    anchors.centerIn: ball
                    width: ball.width * (1.4 + 0.2 * pulse)
                    height: width
                    radius: width / 2
                    color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.1 + 0.1 * pulse)
                    visible: xmasBody.glowing
                    readonly property real pulse: 0.5 - 0.5 * Math.cos(Math.PI * haloTimeline.elapsed / 1.1)
                    FestiveTimeline {
                        id: haloTimeline
                        running: halo.visible && root.decorActive
                    }
                }

                Repeater {
                    model: xmasBody.brewing ? 2 : 0

                    Rectangle {
                        id: wisp
                        required property int index
                        readonly property real t: (wispTimeline.elapsed / 1.5) % 1
                        readonly property real p: (t + index * 0.5) % 1
                        width: root.s(2.6)
                        height: root.s(6)
                        radius: width / 2
                        color: Festive.cream
                        x: ball.x + ball.width * (index === 0 ? 0.24 : 0.68) + Math.sin(p * Math.PI * 2) * root.s(1.4)
                        y: ball.y - height * 0.3 - p * root.s(7)
                        opacity: Math.min(1, 1.2 * Math.sin(p * Math.PI))
                        FestiveTimeline {
                            id: wispTimeline
                            running: root.decorActive
                        }
                    }
                }

                Rectangle {
                    id: ball
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.s(5.5)
                    width: xmasBody.d
                    height: width
                    radius: width / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.lighter(xmasBody.ballColor, 1.3) }
                        GradientStop { position: 0.55; color: xmasBody.ballColor }
                        GradientStop { position: 1.0; color: Qt.darker(xmasBody.ballColor, 1.45) }
                    }
                    border.width: 1
                    border.color: Qt.darker(xmasBody.baseColor, 1.7)

                    Rectangle {
                        x: parent.width * 0.18
                        y: parent.height * 0.1
                        width: parent.width * 0.3
                        height: parent.height * 0.18
                        radius: height / 2
                        rotation: -28
                        color: "white"
                        opacity: 0.45
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.s(3)
                    width: root.s(7)
                    height: root.s(3.5)
                    radius: root.s(1)
                    color: Festive.gold
                    border.width: 1
                    border.color: Qt.darker(Festive.gold, 1.7)
                }

                Canvas {
                    id: caneRing
                    anchors.centerIn: ball
                    width: ball.width + root.s(4.5)
                    height: width
                    opacity: (menuBtn.active || xmasBody.hot) ? 1 : 0
                    visible: opacity > 0
                    rotation: spin
                    readonly property real spin: (spinTimeline.elapsed / 9 % 1) * 360
                    FestiveTimeline {
                        id: spinTimeline
                        running: menuBtn.active && root.decorActive
                        hold: true
                    }
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                    onWidthChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let lw = Math.max(1.5, width * 0.085);
                        let r = (width - lw) / 2;
                        let n = 16;
                        ctx.lineWidth = lw;
                        for (let i = 0; i < n; i++) {
                            ctx.beginPath();
                            ctx.arc(width / 2, height / 2, r, i * 2 * Math.PI / n, (i + 1) * 2 * Math.PI / n);
                            ctx.strokeStyle = i % 2 === 0 ? "#e8364a" : "#fbfdff";
                            ctx.stroke();
                        }
                    }
                }

                Text {
                    anchors.centerIn: ball
                    anchors.verticalCenterOffset: menuBtn.glyphYOffset
                    text: menuBtn.glyph
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(root.isCompact ? 12 : 13)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: xmasBody.glowing ? "#3a1d0a" : Festive.cream
                }
            }

            Loader {
                active: root.xmas && menuBtn.slot === 0
                x: (parent.width - width) / 2 - root.s(2.5)
                y: root.s(-0.5)
                sourceComponent: SantaHat {
                    u: root.px * 0.36
                    swaying: root.decorActive
                    baseRotation: -12
                }
            }

            Loader {
                active: root.xmas && menuBtn.slot === root.menuCount - 1
                x: parent.width - root.px * 11
                y: parent.height - root.px * 9
                sourceComponent: FestiveHolly {
                    u: root.px * 0.42
                    mirrored: true
                }
            }
        }

        MouseArea {
            id: xmasMouse
            anchors.fill: parent
            visible: root.xmas
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                menuBtn.clicked();
            }
        }

        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: menuBtn.glyphYOffset
            visible: root.iconOnly
            text: menuBtn.glyph
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(root.isCompact ? 15 : 16)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: menuBtn.active ? menuBtn.activeColor : (iconMouse.containsMouse ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2))
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            id: iconMouse
            anchors.fill: parent
            visible: root.iconOnly
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: menuBtn.clicked()
        }
    }

    AxisFlow {
        id: buttonsFlow
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: root.btnSpacing
        anchors.centerIn: root.isVertical ? parent : undefined
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.left: root.isVertical ? undefined : parent.left
        anchors.leftMargin: root.isVertical ? 0 : root.s(root.isCompact ? 3 : 4)

        Repeater {
            id: menuRepeater
            model: root.menuItems

            MenuButton {
                id: menuItem
                required property string modelData
                required property int index
                readonly property string itemId: modelData
                slot: index
                slotId: itemId
                glyph: BarModuleRegistry.menuItemIcon(itemId)
                glyphYOffset: itemId === "nightlight" ? -1 : 0
                active: itemId === "sidebar" ? SidebarLeftController.isVisible : (itemId === "nightlight" ? root.nightLightActive : (itemId === "caffeine" ? root.caffeineActive : false))
                activeColor: itemId === "sidebar" ? ThemeBackend.mauve : (itemId === "caffeine" ? Qt.tint(ThemeBackend.peach, "#5c3016") : ThemeBackend.peach)
                onClicked: {
                    if (root.isPreview) return;
                    if (itemId === "sidebar") SidebarLeftController.toggle();
                    else if (itemId === "settings") Caching.dispatchCommand("toggle", "settings", "");
                    else if (itemId === "launcher") Caching.dispatchCommand("toggle", "launcher", "");
                    else if (itemId === "nightlight") root.toggleNightLight();
                    else if (itemId === "caffeine") root.setCaffeine(!root.caffeineActive);
                    else if (itemId === "shuffle") root.shuffleWallpaper(menuItem);
                }
            }
        }
    }
}