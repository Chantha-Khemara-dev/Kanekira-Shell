import QtQuick
import Caelestia.Config
import Caelestia.Models
import Caelestia.State
import qs.components
import qs.components.effects
import qs.services
import qs.utils

Item {
    id: root

    required property FileSystemEntry modelData
    required property ScreenState screenState

    readonly property bool isVideo: /\.(mp4|mkv|webm|mov|avi)$/i.test(modelData.path)
    readonly property string thumbSource: {
        const raw = modelData.path.startsWith("file://") ? modelData.path.slice(7) : modelData.path;
        if (!isVideo)
            return modelData.path.startsWith("file://") ? modelData.path : `file://${raw}`;
        const prefix = Paths.wallsdir.endsWith("/") ? Paths.wallsdir : `${Paths.wallsdir}/`;
        const rel = raw.startsWith(prefix) ? raw.slice(prefix.length) : raw.split("/").pop();
        return `file://${Paths.cache}/video-thumbs/${rel.replace(/\//g, "__")}.jpg`;
    }

    scale: 0.5
    opacity: 0
    z: PathView.z ?? 0 // qmllint disable missing-property

    Component.onCompleted: {
        scale = Qt.binding(() => PathView.isCurrentItem ? 1 : PathView.onPath ? 0.8 : 0);
        opacity = Qt.binding(() => PathView.onPath ? 1 : 0);
    }

    implicitWidth: image.width + Tokens.padding.medium * 2
    implicitHeight: image.height + label.height + Tokens.spacing.extraSmall + Tokens.padding.large + Tokens.padding.medium

    StateLayer {
        id: stateLayer

        radius: Tokens.rounding.large
        onClicked: {
            Wallpapers.setWallpaper(root.modelData.path);
            root.screenState.launcher = false;
        }
    }

    Elevation {
        anchors.fill: image
        radius: image.radius
        opacity: root.PathView.isCurrentItem ? 1 : 0
        level: 4

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }

    ClipRect {
        id: image

        anchors.horizontalCenter: parent.horizontalCenter
        y: Tokens.padding.large
        color: Colours.tPalette.m3surfaceContainer
        radius: Tokens.rounding.large

        implicitWidth: Tokens.sizes.launcher.wallpaperWidth
        implicitHeight: implicitWidth / 16 * 9

        MaterialIcon {
            anchors.centerIn: parent
            text: "image"
            color: Colours.tPalette.m3outline
            fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).weight(Font.DemiBold).build()
        }

        Image {
            anchors.fill: parent
            source: root.thumbSource
            sourceSize: Qt.size(360, 202)
            asynchronous: true
            cache: false
            fillMode: Image.PreserveAspectCrop
            mipmap: true
        }

        StyledRect {
            visible: root.isVideo
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Tokens.padding.small
            implicitWidth: badgeIcon.implicitWidth + Tokens.padding.small * 2
            implicitHeight: badgeIcon.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.full
            color: Qt.rgba(0, 0, 0, 0.55)

            MaterialIcon {
                id: badgeIcon

                anchors.centerIn: parent
                text: "movie"
                color: "white"
                fontStyle: Tokens.font.icon.small
            }
        }
    }

    StyledText {
        id: label

        anchors.top: image.bottom
        anchors.topMargin: Tokens.spacing.extraSmall
        anchors.horizontalCenter: parent.horizontalCenter

        width: image.width - Tokens.padding.medium * 2
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        renderType: Text.QtRendering
        text: root.modelData.relativePath
        font: Tokens.font.label.medium
    }

    Behavior on scale {
        Anim {}
    }

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
