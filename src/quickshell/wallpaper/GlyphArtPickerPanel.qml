import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"
import "../reusables/inputs"
import "../guide/wallpaper"

Item {
    id: overlay

    required property var pickerRoot
    required property Item anchorBar
    required property string barPosition
    signal closeRequested()

    function s(val) {
        return (pickerRoot && typeof pickerRoot.s === "function") ? pickerRoot.s(val) : Scaler.s(val);
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: overlay.closeRequested()
    }

    // Right-click anywhere outside the panel closes it, even right after a
    // dropdown popup was opened (the popup can swallow the MouseArea event).
    TapHandler {
        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: (eventPoint) => {
            const p = overlay.mapToItem(panel, eventPoint.position.x, eventPoint.position.y);
            const inside = p.x >= 0 && p.x <= panel.width && p.y >= 0 && p.y <= panel.height;
            if (!inside) overlay.closeRequested();
        }
    }

    Rectangle {
        id: panel

        width: Math.min(overlay.width > 0 ? overlay.width - overlay.s(40) : overlay.s(540), overlay.s(540))
        height: Math.min(overlay.height > 0 ? overlay.height - overlay.s(120) : overlay.s(420), overlay.s(420))
        x: {
            if (overlay.width <= 0) return 0;
            let ideal = (overlay.anchorBar && overlay.anchorBar.opacity > 0.1)
                ? (overlay.anchorBar.x + overlay.anchorBar.width - width)
                : (overlay.width - width) / 2;
            return Math.max(overlay.s(20), Math.min(overlay.width - width - overlay.s(20), ideal));
        }
        y: {
            if (overlay.height <= 0) return overlay.s(64);
            if (overlay.anchorBar && overlay.anchorBar.opacity > 0.1 && overlay.anchorBar.y >= 0) {
                if (overlay.barPosition === "bottom") {
                    return Math.max(overlay.s(58), overlay.anchorBar.y - height - overlay.s(10));
                }
                return Math.max(overlay.s(58), Math.min(overlay.height - height - overlay.s(20), overlay.anchorBar.y + overlay.anchorBar.height + overlay.s(10)));
            }
            return Math.max(overlay.s(64), Math.round((overlay.height - height) / 2));
        }

        radius: ThemeBackend.clampedBorderRadius > 0 ? Math.max(ThemeBackend.clampedBorderRadius, overlay.s(14)) : overlay.s(14)
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.base, Math.max(0.92, ThemeBackend.elementOpacity))
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
        clip: true

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        MouseArea {
            anchors.fill: parent
            onPressed: (mouse) => { mouse.accepted = true; }
            onWheel: (wheel) => { wheel.accepted = true; }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: overlay.s(14)
            spacing: overlay.s(10)

            RowLayout {
                Layout.fillWidth: true
                spacing: overlay.s(10)

                Text {
                    text: "󰝘"
                    color: ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: overlay.s(18)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: overlay.s(1)

                    Text {
                        text: "Draw the wallpaper as glyphs"
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: overlay.s(13)
                        font.weight: Font.DemiBold
                    }

                    Text {
                        text: "Pictures, GIFs and videos are redrawn as glowing characters"
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: overlay.s(10)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Switch {
                    height: overlay.s(28)
                    horizontalPadding: overlay.s(10)
                    options: ["Off", "On"]
                    currentIndex: Wallpaper.glyphsMode ? 1 : 0
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: overlay.s(11)
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.subtext0
                    activeTextColor: ThemeBackend.crust
                    onValueChanged: (index) => {
                        let want = index === 1;
                        if (want !== Wallpaper.glyphsMode) Wallpaper.toggleGlyphsMode();
                    }
                }

                Rectangle {
                    width: overlay.s(28)
                    height: overlay.s(28)
                    radius: ThemeBackend.clampedBorderRadius
                    color: closeMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.text, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: closeMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: overlay.s(13)
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: overlay.closeRequested()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.alpha(ThemeBackend.text, 0.08)
            }

            Flickable {
                id: scrollArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: settingsContent.implicitHeight + overlay.s(8)
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                GlyphArtSettings {
                    id: settingsContent
                    width: scrollArea.width
                    rootObj: overlay.pickerRoot
                }
            }
        }
    }
}
