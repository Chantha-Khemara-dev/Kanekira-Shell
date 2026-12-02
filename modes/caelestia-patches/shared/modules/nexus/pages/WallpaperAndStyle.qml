pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Components
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Wallpaper & style")

    readonly property bool currentIsVideo: /\.(mp4|mkv|webm|mov|avi)$/i.test(Wallpapers.actualCurrent)
    readonly property string currentThumbSource: {
        const src = Wallpapers.actualCurrent;
        if (!src)
            return "";
        const raw = src.startsWith("file://") ? src.slice(7) : src;
        if (!currentIsVideo)
            return src.startsWith("file://") || src.startsWith("qrc:") || src.startsWith("image:") ? src : `file://${raw}`;
        const prefix = Paths.wallsdir.endsWith("/") ? Paths.wallsdir : `${Paths.wallsdir}/`;
        const rel = raw.startsWith(prefix) ? raw.slice(prefix.length) : raw.split("/").pop();
        return `file://${Paths.cache}/video-thumbs/${rel.replace(/\//g, "__")}.jpg`;
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.large

        ClipRect {
            id: wallWrapper

            Layout.alignment: Qt.AlignHCenter
            implicitWidth: {
                const screen = root.nState.screen;
                return implicitHeight / screen.height * screen.width;
            }
            implicitHeight: {
                const screen = root.nState.screen;
                const cWidth = root.cappedWidth;
                return Math.min(Math.round(cWidth * 0.4), cWidth / screen.width * screen.height);
            }

            color: Colours.tPalette.m3surfaceContainer
            radius: Tokens.rounding.large

            Loader {
                anchors.centerIn: parent
                opacity: Config.background.wallpaperEnabled ? 0 : 1
                active: opacity > 0

                sourceComponent: ColumnLayout {
                    spacing: Tokens.spacing.extraSmall

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "hide_image"
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.extraLarge
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: Tr.tr("Wallpaper disabled")
                        color: Colours.palette.m3onSurfaceVariant
                        font: Tokens.font.body.large
                    }
                }

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            Image {
                anchors.fill: parent
                opacity: Config.background.wallpaperEnabled ? 1 : 0
                source: root.currentThumbSource
                sourceSize: Qt.size(640, 360)
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                mipmap: true

                Behavior on opacity {
                    Anim {
                        type: Anim.SlowEffects
                    }
                }
            }

            StyledRect {
                visible: Config.background.wallpaperEnabled && root.currentIsVideo
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: Tokens.padding.medium
                implicitWidth: wpBadgeIcon.implicitWidth + Tokens.padding.small * 2
                implicitHeight: wpBadgeIcon.implicitHeight + Tokens.padding.extraSmall * 2
                radius: Tokens.rounding.full
                color: Qt.rgba(0, 0, 0, 0.55)

                MaterialIcon {
                    id: wpBadgeIcon

                    anchors.centerIn: parent
                    text: "movie"
                    color: "white"
                    fontStyle: Tokens.font.icon.medium
                }
            }
        }

        ButtonRow {
            Layout.alignment: Qt.AlignHCenter
            spacing: Tokens.spacing.small

            IconTextButton {
                icon: "wallpaper"
                text: Tr.tr("Wallpapers")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                disabled: !Config.background.wallpaperEnabled
                onClicked: root.nState.openSubPage(1) // Wallpaper page
            }

            IconTextButton {
                icon: "palette"
                text: Tr.tr("Colours")
                font: Tokens.font.body.large
                isRound: true
                shapeMorph: true
                type: IconTextButton.Tonal
                horizontalPadding: Tokens.padding.extraLarge
                verticalPadding: Tokens.padding.medium
                onClicked: root.nState.openSubPage(3) // Colours page
            }
        }

        ToggleRow {
            first: true
            text: Tr.tr("Display wallpaper")
            checked: Config.background.wallpaperEnabled
            onToggled: GlobalConfig.background.wallpaperEnabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Transparency")
            // TRANSLATORS: %1/%2 = opacity values from 0 to 1 for the base surface and layered surfaces
            subtext: Tr.tr("Base %1, layers %2").arg(Colours.transparency.base).arg(Colours.transparency.layers)
            checked: Colours.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            text: Tr.tr("Dark theme")
            checked: !Colours.light
            onToggled: Colours.setMode(checked ? "dark" : "light")
        }

        SectionHeader {
            text: Tr.tr("Scale & sizes")
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            first: true
            icon: "format_size"
            label: Tr.tr("Font scale")
            valueLabel: `${Math.round(Config.appearance.font.scale * 100)}%`
            value: Math.max(0, Math.min(1, (Config.appearance.font.scale - 0.7) / 0.8))
            onMoved: v => GlobalConfig.appearance.font.scale = Math.round((0.7 + v * 0.8) * 20) / 20
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "padding"
            label: Tr.tr("Padding scale")
            valueLabel: `${Math.round(Config.appearance.padding.scale * 100)}%`
            value: Math.max(0, Math.min(1, (Config.appearance.padding.scale - 0.5) / 1.1))
            onMoved: v => GlobalConfig.appearance.padding.scale = Math.round((0.5 + v * 1.1) * 20) / 20
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "space_bar"
            label: Tr.tr("Spacing scale")
            valueLabel: `${Math.round(Config.appearance.spacing.scale * 100)}%`
            value: Math.max(0, Math.min(1, (Config.appearance.spacing.scale - 0.5) / 1.1))
            onMoved: v => GlobalConfig.appearance.spacing.scale = Math.round((0.5 + v * 1.1) * 20) / 20
        }

        SliderRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            icon: "rounded_corner"
            label: Tr.tr("Rounding scale")
            valueLabel: `${Math.round(Config.appearance.rounding.scale * 100)}%`
            value: Math.max(0, Math.min(1, Config.appearance.rounding.scale / 2.0))
            onMoved: v => GlobalConfig.appearance.rounding.scale = Math.round((v * 2.0) * 20) / 20
        }

        StepperRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            label: Tr.tr("Border thickness")
            subtext: Tr.tr("Outer frame width in pixels")
            value: Config.border.thickness
            from: 0
            to: 30
            stepSize: 1
            onMoved: v => GlobalConfig.border.thickness = v
        }

        StepperRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            label: Tr.tr("Border rounding")
            subtext: Tr.tr("Inner corner radius in pixels")
            value: Config.border.rounding
            from: 0
            to: 40
            stepSize: 1
            onMoved: v => GlobalConfig.border.rounding = v
        }

        SectionHeader {
            text: Tr.tr("Audio visualiser (Cava)")
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            first: true
            text: Tr.tr("Audio visualiser")
            subtext: Tr.tr("Show Cava bars on the desktop background")
            checked: Config.background.visualiser.enabled
            onToggled: GlobalConfig.background.visualiser.enabled = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Auto-hide behind windows")
            subtext: Tr.tr("Hide the visualiser when tiled windows are open")
            checked: Config.background.visualiser.autoHide
            onToggled: GlobalConfig.background.visualiser.autoHide = checked
        }

        ToggleRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            text: Tr.tr("Blur wallpaper mask")
            subtext: Tr.tr("Use visualiser bars as a blurred wallpaper mask")
            checked: Config.background.visualiser.blur
            onToggled: GlobalConfig.background.visualiser.blur = checked
        }

        StepperRow {
            Layout.topMargin: Tokens.spacing.extraSmall / 2 - parent.spacing

            last: true
            label: Tr.tr("Visualiser bars")
            subtext: Tr.tr("Number of frequency bars for Cava")
            value: GlobalConfig.services.visualiserBars
            from: 16
            to: 128
            stepSize: 4
            onMoved: v => GlobalConfig.services.visualiserBars = v
        }
    }
}
