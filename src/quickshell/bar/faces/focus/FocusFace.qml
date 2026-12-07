import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"

Item {
    id: root

    property var module: null
    property var widget: module

    property string orientation: module ? module.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property bool isCompact: module ? module.isCompact : false
    readonly property var barWindow: module ? module.barWindow : null
    readonly property bool moduleActive: module ? module.moduleActive : true
    readonly property bool isSolid: module ? module.isSolid : false
    readonly property bool distinctPills: module ? module.distinctPills : false
    readonly property real barOpacity: ThemeBackend.elementOpacity

    readonly property string displayText: CurrentFocus.displayText
    readonly property bool isFocused: CurrentFocus.isFocused
    readonly property bool isFaceVisible: isFocused

    property real startPadding: (isSolid && !distinctPills) ? 0 : (barWindow ? barWindow.cs(6) : 6)
    property real endPadding: (isSolid && !distinctPills) ? 0 : (barWindow ? barWindow.cs(12) : 12)
    property real maxLength: barWindow ? barWindow.cs(300) : 300
    property real maxTextLength: Math.max(0, maxLength - (startPadding + (isVertical ? focusIconButton.height : focusIconButton.width) + innerLayout.spacing + endPadding))
    property real targetLength: (moduleActive && isFocused) ? Math.min(maxLength, startPadding + (isVertical ? focusIconButton.height : focusIconButton.width) + innerLayout.spacing + (isVertical ? titleClipRect.height : titleTextMain.width) + endPadding) : 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    AxisFlow {
        id: innerLayout
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.left: root.isVertical ? undefined : parent.left
        anchors.leftMargin: root.isVertical ? 0 : root.startPadding
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.top: root.isVertical ? parent.top : undefined
        anchors.topMargin: root.isVertical ? root.startPadding : 0
        anchors.horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
        spacing: (root.isVertical && isSolid && !distinctPills) ? 0 : (barWindow ? barWindow.cs(root.isCompact ? 5 : 6) : (root.isCompact ? 5 : 6))

        IconButton {
            id: focusIconButton
            width: barWindow ? barWindow.cs(root.isCompact ? 28 : 30) : (root.isCompact ? 28 : 30)
            height: barWindow ? barWindow.cs(root.isCompact ? 28 : 30) : (root.isCompact ? 28 : 30)
            cornerRadius: barWindow ? barWindow.cs(root.isCompact ? 9 : 10) : (root.isCompact ? 9 : 10)
            buttonIcon: focusAppIcon.ready ? "" : (CurrentFocus.isDesktop ? "󰟀" : "󰣆")
            iconFontSize: barWindow ? barWindow.cs(root.isCompact ? 14 : 15) : (root.isCompact ? 14 : 15)
            accentColor: root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ((root.isVertical && isSolid && !distinctPills) ? "transparent" : ThemeBackend.surface0)
            bgOpacity: root.barOpacity
            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
            onClicked: {
                Caching.dispatchCommand("toggle", "launcher", "");
            }

            // Game windows often put their version in WM_CLASS ("Minecraft* 26.2"),
            // so they never match a .desktop entry. Map them to a real theme icon.
            readonly property var iconAliases: [
                { "pattern": /^minecraft(\s|\*|$)/i, "icon": "com.mojang.Minecraft" }
            ]

            function themeIconPath(name) {
                if (typeof Quickshell === "undefined" || typeof Quickshell.iconPath !== "function") return "";
                return String(Quickshell.iconPath(String(name)) || "");
            }

            readonly property string resolvedIconName: {
                if (CurrentFocus.isDesktop) return "";
                let cls = String(CurrentFocus.appClass || "").trim();
                if (!cls || cls === "Unknown") return "";
                let candidates = [];
                if (typeof AppMatcher !== "undefined") {
                    let resolved = typeof AppMatcher.resolveWindow === "function"
                        ? String(AppMatcher.resolveWindow(cls, CurrentFocus.windowTitle || CurrentFocus.displayText || "") || "").trim()
                        : (typeof AppMatcher.resolve === "function" ? String(AppMatcher.resolve(cls) || "").trim() : "");
                    if (resolved === "serpantinum-settings") return "preferences-system";
                    if (resolved) candidates.push(resolved);
                }
                candidates.push(cls);
                candidates.push(cls.toLowerCase());
                if (typeof DesktopEntries !== "undefined") {
                    for (let i = 0; i < candidates.length; i++) {
                        let cid = candidates[i];
                        let entry = DesktopEntries.byId(cid) || DesktopEntries.byId(cid.replace(/\.desktop$/, ""));
                        if (entry && entry.icon) return String(entry.icon);
                    }
                    if (typeof DesktopEntries.heuristicLookup === "function") {
                        let hEntry = DesktopEntries.heuristicLookup(cls);
                        if (hEntry && hEntry.icon) return String(hEntry.icon);
                    }
                }
                for (let i = 0; i < iconAliases.length; i++) {
                    if (iconAliases[i].pattern.test(cls)) {
                        let aliasIcon = String(iconAliases[i].icon);
                        let aliasPath = themeIconPath(aliasIcon);
                        return aliasPath !== "" ? aliasPath : aliasIcon;
                    }
                }
                // Last resort: strip a trailing version and look for that icon name.
                let base = cls.toLowerCase().replace(/[\s*]+v?\d[\w.\- ]*$/, "").trim();
                if (base !== "" && base !== cls.toLowerCase()) {
                    let basePath = themeIconPath(base);
                    if (basePath !== "") return basePath;
                }
                return cls.toLowerCase();
            }

            Image {
                id: focusAppIcon
                z: 2
                anchors.centerIn: parent
                width: barWindow ? barWindow.cs(root.isCompact ? 16 : 18) : (root.isCompact ? 16 : 18)
                height: width
                sourceSize.width: Math.ceil(width * 2)
                sourceSize.height: Math.ceil(height * 2)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                readonly property bool ready: source !== "" && status === Image.Ready
                visible: ready
                source: {
                    let ic = focusIconButton.resolvedIconName;
                    if (!ic) return "";
                    if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://")) return ic;
                    if (ic.startsWith("/")) return "file://" + ic;
                    let baseName = ic.replace(/\.(png|svg|xpm|ico)$/i, "");
                    if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
                        let resolved = Quickshell.iconPath(ic, true) || Quickshell.iconPath(baseName, true);
                        if (resolved && resolved.length > 0) return resolved.startsWith("/") ? ("file://" + resolved) : resolved;
                        return "";
                    }
                    return "image://icon/" + baseName;
                }
            }

            Loader {
                active: Festive.decorations && root.isFocused
                z: 10
                x: focusIconButton.width - width * 0.72
                y: -height * 0.38
                sourceComponent: SantaHat {
                    u: (root.barWindow ? root.barWindow.cs(1) : 1) * 0.56
                    swaying: root.isFocused
                    baseRotation: -12
                }
            }

            Loader {
                active: Festive.decorations && root.isFocused
                z: 10
                x: -((root.barWindow ? root.barWindow.cs(1) : 1) * 2)
                y: focusIconButton.height - height * 0.72
                sourceComponent: FestiveSnowflake {
                    size: (root.barWindow ? root.barWindow.cs(1) : 1) * 5
                }
            }
        }

        Item {
            id: titleClipRect
            width: root.isVertical ? focusIconButton.width : Math.min(root.maxTextLength, titleTextMain.width)
            height: root.isVertical ? Math.min(titleTextMain.implicitWidth, root.maxTextLength) : titleTextMain.height
            clip: true

            Behavior on width {
                enabled: !root.isVertical && (barWindow ? (barWindow.startupCascadeFinished && !barWindow.positionChanging) : true)
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }

            Item {
                id: rotator
                anchors.centerIn: parent
                width: root.isVertical ? titleClipRect.height : titleClipRect.width
                height: root.isVertical ? titleClipRect.width : titleClipRect.height
                rotation: root.isVertical ? 90 : 0

                Text {
                    id: titleTextMain
                    text: root.displayText
                    font.family: root.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
                    font.pixelSize: barWindow ? barWindow.cs(root.isCompact ? 11 : 12) : (root.isCompact ? 11 : 12)
                    font.weight: root.isVertical ? Font.Normal : Font.DemiBold
                    color: (root.isVertical || root.isCompact) ? ThemeBackend.text : ThemeBackend.subtext1
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    width: root.isVertical ? rotator.width : Math.min(implicitWidth, root.maxTextLength)

                    property string targetText: root.displayText
                    onTargetTextChanged: {
                        if (root.isVertical) return;
                        if (titleTextMain.text === "" || targetText === "") {
                            titleTextMain.text = targetText;
                            return;
                        }
                        if (titleFadeAnim.running) titleFadeAnim.stop();
                        titleFadeAnim.start();
                    }

                    SequentialAnimation {
                        id: titleFadeAnim
                        NumberAnimation { target: titleTextMain; property: "opacity"; to: 0.0; duration: 80; easing.type: Easing.OutQuad }
                        ScriptAction { script: titleTextMain.text = titleTextMain.targetText; }
                        NumberAnimation { target: titleTextMain; property: "opacity"; to: 1.0; duration: 120; easing.type: Easing.InQuad }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.isVertical
        cursorShape: Qt.PointingHandCursor
        z: -1
        onClicked: {
            Caching.dispatchCommand("toggle", "launcher", "");
        }
    }

}
