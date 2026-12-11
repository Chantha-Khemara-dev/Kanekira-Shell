import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../singletons/widgetcontrols"
import "../"

PanelWindow {
    id: desktopMenuWindow

    screen: DesktopMenuController.screen

    WlrLayershell.namespace: "desktopmenu"
    WlrLayershell.layer: WlrLayer.Bottom
    focusable: desktopMenuWindow.isVisible
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    onIsVisibleChanged: {
        if (isVisible) {
            rootContainer.forceActiveFocus();
            updateNightLightState();
            closeAnim.stop();
            openAnim.restart();
        } else {
            openAnim.stop();
            closeAnim.restart();
        }
    }

    Component.onCompleted: {
        updateNightLightState();
    }

    mask: Region {
        item: (desktopMenuWindow.isVisible || menuContainer.animProgress > 0.001) ? maskTarget : null
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    property bool isVisible: DesktopMenuController.isVisible
    property bool isWidgetMode: DesktopMenuController.mode === "widget"
    property real targetX: DesktopMenuController.targetX
    property real targetY: DesktopMenuController.targetY
    property bool isNightLightActive: false

    property int configRevision: 0
    property string popupStyle: {
        let _revision = configRevision;
        let cfg = (typeof Config !== "undefined") ? (Config.getSetting("desktopMenu", {}) || {}) : {};
        return cfg.style === "soft" || cfg.style === "solid" ? cfg.style : "glass";
    }
    property color popupSectionColor: {
        if (popupStyle === "solid") return Qt.alpha(menuBackgroundColor, 0.97);
        if (popupStyle === "soft") return Qt.alpha(menuBackgroundColor, 0.74);
        return ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(menuBackgroundColor, Math.max(0.72, ThemeBackend.elementOpacity));
    }
    property color popupBorderColor: Qt.alpha(ThemeBackend.text, popupStyle === "solid" ? 0.18 : (popupStyle === "soft" ? 0.15 : 0.10))
    property bool popupBlurEnabled: popupStyle !== "solid"

    Connections {
        target: DesktopMenuController

        function onMenuTriggered() {
            rootContainer.forceActiveFocus();
            closeAnim.stop();
            openAnim.restart();
        }
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        ignoreUnknownSignals: true
        function onSettingsLoaded() {
            desktopMenuWindow.configRevision++;
            desktopMenuWindow.updateNightLightState();
        }
        function onRawSettingsChanged() { desktopMenuWindow.configRevision++; }
    }

    Connections {
        target: (typeof Gamma !== "undefined") ? Gamma : null
        ignoreUnknownSignals: true
        function onSettingsChanged() {
            desktopMenuWindow.updateNightLightState();
        }
    }

    property real cornerRadius: {
        let dummy = configRevision;
        return (typeof ThemeBackend !== "undefined" && ThemeBackend.borderRadius !== undefined && ThemeBackend.borderRadius !== null)
            ? ThemeBackend.borderRadius
            : s(12);
    }

    property color menuBackgroundColor: {
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.base) {
            return ThemeBackend.base;
        }
        return "#1e1e2e";
    }

    property color buttonColor: {
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.surface0) {
            return ThemeBackend.surface0;
        }
        return "#313244";
    }

    property color primaryButtonColor: {
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.primary) {
            return ThemeBackend.primary;
        }
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.blue) {
            return ThemeBackend.blue;
        }
        return "#89b4fa";
    }

    property color primaryTextColor: {
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.base) {
            return ThemeBackend.base;
        }
        return "#1e1e2e";
    }

    property real menuWidth: s(214)
    property real menuHeight: contentCol.implicitHeight
    property real menuOffset: s(3)

    property real clampedX: {
        let w = menuWidth;
        let margin = s(8);
        let dockMargin = 0;
        let isDockRight = false;
        let isDockLeft = false;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.dock && Config.rawSettings.dock.enabled !== false) {
            let pos = Config.rawSettings.dock.position || "bottom";
            let sz = s((Config.rawSettings.dock.elementSize || 44) + 20);
            if (pos === "right") { isDockRight = true; dockMargin = sz; }
            else if (pos === "left") { isDockLeft = true; dockMargin = sz; }
        }
        let maxRight = desktopMenuWindow.width - margin - (isDockRight ? dockMargin : 0);
        let minLeft = margin + (isDockLeft ? dockMargin : 0);
        let off = (targetX + w > maxRight) ? -menuOffset : menuOffset;
        if (targetX + w > maxRight) {
            return Math.max(minLeft, targetX - w + off);
        }
        return Math.max(minLeft, Math.min(maxRight - w, targetX + off));
    }

    property real clampedY: {
        let h = menuHeight;
        let margin = s(8);
        let dockMargin = 0;
        let isDockBottom = false;
        let isDockTop = false;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.dock && Config.rawSettings.dock.enabled !== false) {
            let pos = Config.rawSettings.dock.position || "bottom";
            let sz = s((Config.rawSettings.dock.elementSize || 44) + 20);
            if (pos === "bottom") { isDockBottom = true; dockMargin = sz; }
            else if (pos === "top") { isDockTop = true; dockMargin = sz; }
        }
        let maxBottom = desktopMenuWindow.height - margin - (isDockBottom ? dockMargin : 0);
        let minTop = margin + (isDockTop ? dockMargin : 0);
        let off = (targetY + h > maxBottom) ? -menuOffset : menuOffset;
        if (targetY + h > maxBottom) {
            return Math.max(minTop, targetY - h + off);
        }
        return Math.max(minTop, Math.min(maxBottom - h, targetY + off));
    }

    property bool alignRight: (targetX + menuWidth > desktopMenuWindow.width - s(8))

    visible: isVisible || menuContainer.animProgress > 0.001

    Timer {
        id: reloadTimer
        interval: 50
        repeat: false
        onTriggered: desktopMenuWindow.reloadShell()
    }

    function updateNightLightState() {
        let anyEnabled = false;
        if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
            anyEnabled = Gamma.isAnyEnabled();
        } else if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
            let ds = Config.getSetting("display", {"monitors": {}});
            let mons = (ds && ds.monitors) ? ds.monitors : {};
            for (let mName in mons) {
                if (mons[mName] && mons[mName].enabled) {
                    anyEnabled = true;
                    break;
                }
            }
        }
        isNightLightActive = anyEnabled;
    }

    function toggleNightLight() {
        if (typeof Sounds !== "undefined" && typeof Sounds.playSfx === "function") {
            Sounds.playSfx("system/quick_click.wav");
        }
        let target = !isNightLightActive;
        if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
            target = !Gamma.isAnyEnabled();
        }
        isNightLightActive = target;

        // Global toggle: warm right now with the configured warmth, regardless of the schedule window
        if (typeof Gamma !== "undefined" && typeof Gamma.setEnabled === "function") {
            Gamma.setEnabled("", target);
        }
        updateNightLightState();
    }

    function shuffleWallpaper() {
        let scr = desktopMenuWindow.screen || DesktopMenuController.screen;
        let scrName = (scr && scr.name) ? scr.name : "all";

        let scrW = desktopMenuWindow.width > 0 ? desktopMenuWindow.width : ((scr && scr.geometry && scr.geometry.width) ? scr.geometry.width : 1920);
        let scrH = desktopMenuWindow.height > 0 ? desktopMenuWindow.height : ((scr && scr.geometry && scr.geometry.height) ? scr.geometry.height : 1080);
        let posX = Math.max(desktopMenuWindow.clampedX, Math.min(desktopMenuWindow.clampedX + desktopMenuWindow.menuWidth, desktopMenuWindow.targetX));
        let posY = Math.max(desktopMenuWindow.clampedY, Math.min(desktopMenuWindow.clampedY + desktopMenuWindow.menuHeight, desktopMenuWindow.targetY));
        let normX = scrW > 0 ? Math.max(0.0, Math.min(1.0, posX / scrW)) : 0.5;
        let normY = scrH > 0 ? Math.max(0.0, Math.min(1.0, posY / scrH)) : 0.5;

        DesktopMenuController.menuOriginX = normX;
        DesktopMenuController.menuOriginY = normY;
        DesktopMenuController.isMenuShuffle = true;

        Wallpaper.shuffle(scrName, "circle:" + normX + ":" + normY);
    }

    function lockScreen() {
        DesktopMenuController.hide();
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let scriptPath = dir ? (dir + "/scripts/lock.sh") : "lock.sh";
        Quickshell.execDetached(["bash", scriptPath]);
    }

    function reloadShell() {
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let cmd = (dir ? "if [ -f '" + dir + "/scripts/reload.sh' ]; then bash '" + dir + "/scripts/reload.sh'; else " : "")
            + "if command -v serpantinum >/dev/null 2>&1; then serpantinum reload; elif command -v qs_manager.sh >/dev/null 2>&1; then qs_manager.sh reload; else pkill -USR1 quickshell || pkill -HUP quickshell; fi"
            + (dir ? "; fi" : "");
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    function widgetMonitorName() {
        return (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
    }

    function openRedactor(selectedWidgetId) {
        DesktopMenuController.hide();
        let targetId = selectedWidgetId !== undefined ? String(selectedWidgetId) : "";
        let mon = (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let scriptPath = dir ? (dir + "/scripts/redactor.sh") : "redactor.sh";
        Quickshell.execDetached(["bash", scriptPath, mon, targetId]);
    }

    function openGuide(tab) {
        DesktopMenuController.hide();
        let targetTab = tab !== undefined ? String(tab).trim() : "";
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let args = "toggle settings" + (targetTab ? (" " + targetTab) : "");
        let cmd = (dir ? ("if [ -f '" + dir + "/scripts/qs_manager.sh' ]; then bash '" + dir + "/scripts/qs_manager.sh' " + args + "; else ") : "")
            + "if command -v serpantinum >/dev/null 2>&1; then serpantinum msg " + args + "; elif command -v qs_manager.sh >/dev/null 2>&1; then qs_manager.sh " + args + "; fi"
            + (dir ? "; fi" : "");
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    Item {
        id: rootContainer
        anchors.fill: parent
        focus: desktopMenuWindow.isVisible
        Keys.onEscapePressed: DesktopMenuController.hide()

        onActiveFocusChanged: {
            if (!activeFocus && desktopMenuWindow.isVisible && menuContainer.animProgress > 0.5) {
                DesktopMenuController.hide();
            }
        }

        Item {
            id: maskTarget
            x: desktopMenuWindow.clampedX
            y: desktopMenuWindow.clampedY
            width: desktopMenuWindow.menuWidth
            height: desktopMenuWindow.menuHeight
        }

        Item {
            id: menuContainer

            property real animProgress: 0.0

            NumberAnimation {
                id: openAnim
                target: menuContainer
                property: "animProgress"
                from: menuContainer.animProgress > 0.8 ? 0.2 : 0.0
                to: 1.0
                duration: 240
                easing.type: Easing.OutQuint
            }

            NumberAnimation {
                id: closeAnim
                target: menuContainer
                property: "animProgress"
                to: 0.0
                duration: 150
                easing.type: Easing.InOutCubic
                onFinished: {
                    if (!desktopMenuWindow.isVisible) {
                        menuContainer.animProgress = 0.0;
                    }
                }
            }

            x: desktopMenuWindow.clampedX
            y: desktopMenuWindow.clampedY
            width: desktopMenuWindow.menuWidth
            height: desktopMenuWindow.menuHeight

            opacity: Math.max(0.0, Math.min(1.0, animProgress * 2.5))

            transform: Scale {
                origin.x: desktopMenuWindow.targetX - desktopMenuWindow.clampedX
                origin.y: desktopMenuWindow.targetY - desktopMenuWindow.clampedY
                xScale: Math.max(0.0, menuContainer.animProgress)
                yScale: Math.max(0.0, menuContainer.animProgress)
            }

            Column {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: desktopMenuWindow.s(2)

                // ================= DESKTOP MODE (Top Icon Bar) =================
                RowLayout {
                    visible: !desktopMenuWindow.isWidgetMode
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 0

                    Item {
                        visible: desktopMenuWindow.alignRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        id: iconButtonsBox
                        Layout.preferredWidth: desktopMenuWindow.menuWidth
                        Layout.preferredHeight: iconRow.implicitHeight + desktopMenuWindow.s(8)
                        color: desktopMenuWindow.popupSectionColor
                        radius: desktopMenuWindow.cornerRadius
                        border.width: 1
                        border.color: desktopMenuWindow.popupBorderColor
                        clip: true

                        WallpaperBlur {
                            z: -1
                            anchors.fill: parent
                            radius: parent.radius
                            visible: desktopMenuWindow.popupBlurEnabled
                        }

                        Row {
                            id: iconRow
                            anchors.centerIn: parent
                            spacing: desktopMenuWindow.s(4)

                            IconButton {
                                width: desktopMenuWindow.s(38)
                                height: desktopMenuWindow.s(36)
                                size: height
                                cornerRadius: desktopMenuWindow.s(8)
                                accentColor: desktopMenuWindow.primaryButtonColor
                                bgOpacity: ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.primaryTextColor
                                buttonIcon: "󰒝"
                                iconFontSize: desktopMenuWindow.s(16)
                                onClicked: {
                                    desktopMenuWindow.shuffleWallpaper();
                                    DesktopMenuController.hide();
                                }
                            }

                            IconButton {
                                id: nightLightBtn
                                width: desktopMenuWindow.s(38)
                                height: desktopMenuWindow.s(36)
                                size: height
                                cornerRadius: desktopMenuWindow.s(8)
                                accentColor: desktopMenuWindow.isNightLightActive
                                    ? ((typeof ThemeBackend !== "undefined" && ThemeBackend.peach) ? ThemeBackend.peach : "#fab387")
                                    : desktopMenuWindow.buttonColor
                                bgOpacity: ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.isNightLightActive
                                    ? ((typeof ThemeBackend !== "undefined" && ThemeBackend.crust) ? ThemeBackend.crust : ((typeof ThemeBackend !== "undefined" && ThemeBackend.base) ? ThemeBackend.base : "#1e1e2e"))
                                    : ((typeof ThemeBackend !== "undefined" && ThemeBackend.text) ? ThemeBackend.text : "#cdd6f4")
                                buttonIcon: "󰖔"
                                iconOffsetY: -1
                                iconFontSize: desktopMenuWindow.s(16)
                                onClicked: desktopMenuWindow.toggleNightLight()
                            }

                            IconButton {
                                id: screenshotBtn
                                width: desktopMenuWindow.s(38)
                                height: desktopMenuWindow.s(36)
                                size: height
                                cornerRadius: desktopMenuWindow.s(8)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: ThemeBackend.elementOpacity
                                textColor: ThemeBackend.text
                                buttonIcon: "󰄀"
                                iconFontSize: desktopMenuWindow.s(16)
                                onClicked: {
                                    DesktopMenuController.hide();
                                    Quickshell.execDetached(["serpantinum", "screenshot"]);
                                }
                            }

                            IconButton {
                                id: reloadBtn
                                width: desktopMenuWindow.s(38)
                                height: desktopMenuWindow.s(36)
                                size: height
                                cornerRadius: desktopMenuWindow.s(8)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: ThemeBackend.elementOpacity
                                textColor: ThemeBackend.text
                                buttonIcon: "󰑐"
                                iconFontSize: desktopMenuWindow.s(16)
                                onClicked: {
                                    DesktopMenuController.hide();
                                    reloadTimer.restart();
                                }
                            }

                            IconButton {
                                id: lockBtn
                                width: desktopMenuWindow.s(38)
                                height: desktopMenuWindow.s(36)
                                size: height
                                cornerRadius: desktopMenuWindow.s(8)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: ThemeBackend.elementOpacity
                                textColor: ThemeBackend.text
                                buttonIcon: ""
                                iconFontSize: desktopMenuWindow.s(16)
                                onClicked: desktopMenuWindow.lockScreen()
                            }
                        }
                    }

                    Item {
                        visible: !desktopMenuWindow.alignRight
                        Layout.fillWidth: true
                    }
                }

                // ================= WIDGET MODE (Clean Card Menu) =================
                Rectangle {
                    id: widgetMenuCard
                    visible: desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: widgetMenuCol.implicitHeight + desktopMenuWindow.s(12)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: 1
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled
                    }

                    Column {
                        id: widgetMenuCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(6)
                        spacing: desktopMenuWindow.s(6)

                        // 1. Drag Handle Header Bar (ជំនួសប៊ូតុងចំណុច ៦ ធម្មតា)
                        Rectangle {
                            id: dragHandle
                            width: parent.width
                            height: desktopMenuWindow.s(34)
                            radius: desktopMenuWindow.s(8)
                            color: dragMa.pressed
                                ? Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.28)
                                : (dragMa.containsMouse
                                    ? Qt.alpha(ThemeBackend.text, 0.10)
                                    : Qt.alpha(ThemeBackend.text, 0.05))
                            border.width: 1
                            border.color: dragMa.pressed
                                ? Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.5)
                                : Qt.alpha(ThemeBackend.text, 0.08)

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: desktopMenuWindow.s(10)
                                anchors.rightMargin: desktopMenuWindow.s(10)
                                spacing: desktopMenuWindow.s(8)

                                // Grip dots (6 dots)
                                Item {
                                    Layout.preferredWidth: desktopMenuWindow.s(12)
                                    Layout.preferredHeight: desktopMenuWindow.s(16)
                                    Layout.alignment: Qt.AlignVCenter

                                    Repeater {
                                        model: 6
                                        Rectangle {
                                            width: desktopMenuWindow.s(3)
                                            height: desktopMenuWindow.s(3)
                                            radius: width / 2
                                            color: dragMa.pressed
                                                ? desktopMenuWindow.primaryButtonColor
                                                : Qt.alpha(ThemeBackend.text, 0.65)
                                            x: (index % 2) * desktopMenuWindow.s(6)
                                            y: Math.floor(index / 2) * desktopMenuWindow.s(6)
                                        }
                                    }
                                }

                                Text {
                                    text: dragMa.pressed ? "Moving widget..." : "Drag to move"
                                    color: dragMa.pressed
                                        ? desktopMenuWindow.primaryButtonColor
                                        : Qt.alpha(ThemeBackend.text, 0.85)
                                    font.pixelSize: desktopMenuWindow.s(12)
                                    font.weight: Font.Medium
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "󰆾"
                                    color: Qt.alpha(ThemeBackend.text, 0.45)
                                    font.pixelSize: desktopMenuWindow.s(13)
                                }
                            }

                            MouseArea {
                                id: dragMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                property real startPointerX: 0
                                property real startPointerY: 0
                                property real startWidgetX: 0
                                property real startWidgetY: 0

                                function endDrag() {
                                    DesktopMenuController.draggingWidgetId = "";
                                    DesktopMenuController.hide();
                                }

                                onPressed: (mouse) => {
                                    let wId = DesktopMenuController.targetWidgetId;
                                    if (!wId) return;
                                    let p = dragHandle.mapToItem(null, mouse.x, mouse.y);
                                    startPointerX = p.x;
                                    startPointerY = p.y;
                                    startWidgetX = DesktopMenuController.targetWidgetX;
                                    startWidgetY = DesktopMenuController.targetWidgetY;
                                    DesktopMenuController.draggingWidgetId = String(wId);
                                    mouse.accepted = true;
                                }

                                onPositionChanged: (mouse) => {
                                    if (!pressed) return;
                                    let wId = DesktopMenuController.targetWidgetId;
                                    if (!wId || typeof WidgetSync === "undefined") return;
                                    let p = dragHandle.mapToItem(null, mouse.x, mouse.y);
                                    let maxX = Math.max(0, desktopMenuWindow.width - DesktopMenuController.targetWidgetW);
                                    let maxY = Math.max(0, desktopMenuWindow.height - DesktopMenuController.targetWidgetH);
                                    let nx = Math.round(Math.max(0, Math.min(maxX, startWidgetX + (p.x - startPointerX))));
                                    let ny = Math.round(Math.max(0, Math.min(maxY, startWidgetY + (p.y - startPointerY))));
                                    DesktopMenuController.targetWidgetX = nx;
                                    DesktopMenuController.targetWidgetY = ny;
                                    WidgetSync.setPosition(desktopMenuWindow.widgetMonitorName(), String(wId), nx, ny);
                                }

                                onReleased: endDrag()
                                onCanceled: endDrag()
                            }
                        }

                        // Divider ស្តើង
                        Rectangle {
                            width: parent.width - desktopMenuWindow.s(8)
                            height: 1
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: Qt.alpha(ThemeBackend.text, 0.08)
                        }

                        // 2. Open Redactor (ប៊ូតុងគោល - Primary Highlight)
                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰏫"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Edit in Redactor"
                            accentColor: Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.22)
                            bgOpacity: 1.0
                            textColor: desktopMenuWindow.primaryButtonColor
                            onClicked: {
                                desktopMenuWindow.openRedactor(DesktopMenuController.targetWidgetId);
                            }
                        }

                        // 3. Widget Settings
                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰒓"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Widget Settings"
                            accentColor: Qt.alpha(ThemeBackend.text, 0.06)
                            bgOpacity: 1.0
                            textColor: ThemeBackend.text
                            onClicked: {
                                desktopMenuWindow.openGuide("display_widgets");
                            }
                        }

                        // 4. Delete Widget (Destructive Red)
                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰆴"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Remove Widget"
                            accentColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.red)
                                ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.16)
                                : "#452026"
                            bgOpacity: 1.0
                            textColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.red)
                                ? ThemeBackend.red
                                : "#f38ba8"
                            onClicked: {
                                let wId = DesktopMenuController.targetWidgetId;
                                if (wId) {
                                    let mon = desktopMenuWindow.widgetMonitorName();
                                    if (typeof WidgetSync !== "undefined") {
                                        WidgetSync.removeWidget(mon, wId);
                                    }
                                }
                                DesktopMenuController.hide();
                            }
                        }
                    }
                }


                Rectangle {
                    id: clickButtonsBox
                    // Every row left in here is desktop-only now: the widget
                    // mode's "Open Redactor" row was removed as a duplicate
                    // of the old pencil button, replaced by the drag grip.
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: clickButtonsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: 1
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled
                    }

                    Column {
                        id: clickButtonsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰸉"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.theme.wallpaper.select_wallpaper", "Select Wallpaper");
                                    if (val && val !== "guide.theme.wallpaper.select_wallpaper") return val;
                                    return "Select Wallpaper";
                                }
                                return "Select Wallpaper";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
                                if (dir) {
                                    Quickshell.execDetached(["bash", "-c", dir + "/scripts/qs_manager.sh toggle wallpaper"]);
                                } else {
                                    Quickshell.execDetached(["bash", "-c", "qs_manager.sh toggle wallpaper"]);
                                }
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰝘"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: (typeof Wallpaper !== "undefined" && Wallpaper.glyphsMode) ? "Glyph Art: On" : "Glyph Art: Off"
                            accentColor: (typeof Wallpaper !== "undefined" && Wallpaper.glyphsMode) ? Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.28) : desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                if (typeof Wallpaper !== "undefined") Wallpaper.toggleGlyphsMode();
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰕰"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.display.widgets.open", "Widget Redactor");
                                    if (val && val !== "guide.display.widgets.open") return val;
                                    return "Widget Redactor";
                                }
                                return "Widget Redactor";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                desktopMenuWindow.openRedactor("");
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰕮"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Edit shell layout"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                ShellLayoutEditorController.toggle();
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰏘"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.tabs.theme", "Theme");
                                    if (val && val !== "guide.tabs.theme") return val;
                                    return "Theme";
                                }
                                return "Theme";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                desktopMenuWindow.openGuide("theme");
                            }
                        }
                    }
                }

                Rectangle {
                    id: quickAppsBox
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: quickAppsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: 1
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled
                    }

                    Column {
                        id: quickAppsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰆍"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Open in Terminal"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached(["kitty", "--single-instance"]);
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰉋"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Open File Manager"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached(["nautilus"]);
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰍹"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Display & Project"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/display-switcher"]);
                            }
                        }
                    }
                }

                Rectangle {
                    id: settingsBox
                    // In widget mode the pill above already carries the gear
                    // (widget settings), so this box only shows on the desktop.
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: settingsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: 1
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled
                    }

                    Column {
                        id: settingsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰒓"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("widgets.guide.name", "Settings");
                                    if (val && val !== "widgets.guide.name") return val;
                                    return "Settings";
                                }
                                return "Settings";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                if (desktopMenuWindow.isWidgetMode) {
                                    desktopMenuWindow.openGuide("display_widgets");
                                } else {
                                    desktopMenuWindow.openGuide("");
                                }
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰖳"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Switch to Windows 11"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "win11"]);
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(8)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰔉"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Switch to Caelestia"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: ThemeBackend.elementOpacity
                            textColor: ThemeBackend.text
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "caelestia"]);
                            }
                        }
                    }
                }
            }
        }
    }
}
