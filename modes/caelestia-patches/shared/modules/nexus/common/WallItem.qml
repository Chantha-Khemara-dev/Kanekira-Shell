pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    property string source
    readonly property bool isVideo: /\.(mp4|mkv|webm|mov|avi)$/i.test(root.source)
    readonly property string thumbSource: {
        if (!root.source)
            return "";
        const raw = root.source.startsWith("file://") ? root.source.slice(7) : root.source;
        if (!isVideo)
            return root.source.startsWith("file://") || root.source.startsWith("qrc:") || root.source.startsWith("image:") ? root.source : `file://${raw}`;
        const prefix = Paths.wallsdir.endsWith("/") ? Paths.wallsdir : `${Paths.wallsdir}/`;
        const rel = raw.startsWith(prefix) ? raw.slice(prefix.length) : raw.split("/").pop();
        return `file://${Paths.cache}/video-thumbs/${rel.replace(/\//g, "__")}.jpg`;
    }
    property alias text: label.text
    property alias radius: imgWrapper.radius
    property alias imgHeight: imgWrapper.implicitHeight
    property bool fillLabel: true

    signal clicked

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight

    ColumnLayout {
        id: layout

        anchors.fill: parent
        spacing: Tokens.spacing.small

        ClipRect {
            id: imgWrapper

            Layout.fillWidth: true
            implicitHeight: width
            radius: Tokens.rounding.largeIncreased
            color: Colours.tPalette.m3surfaceContainer

            MaterialIcon {
                anchors.centerIn: parent
                visible: img.status !== Image.Ready
                text: root.isVideo ? "movie" : "image"
                color: Colours.tPalette.m3outline
                fontStyle: Tokens.font.icon.extraLarge
            }

            Image {
                id: img

                anchors.fill: parent
                source: root.thumbSource
                sourceSize: Qt.size(320, 320)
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
                implicitWidth: videoBadgeIcon.implicitWidth + Tokens.padding.small * 2
                implicitHeight: videoBadgeIcon.implicitHeight + Tokens.padding.extraSmall * 2
                radius: Tokens.rounding.full
                color: Qt.rgba(0, 0, 0, 0.55)

                MaterialIcon {
                    id: videoBadgeIcon

                    anchors.centerIn: parent
                    text: "movie"
                    color: "white"
                    fontStyle: Tokens.font.icon.small
                }
            }
        }

        StyledText {
            id: label

            Layout.bottomMargin: Tokens.padding.small
            Layout.fillWidth: true
            color: Colours.palette.m3onSurfaceVariant
            font: Tokens.font.label.builders.small.weight(Font.Medium).build()
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
    }

    StateLayer {
        id: stateLayer

        anchors.bottomMargin: root.fillLabel ? 0 : layout.implicitHeight - imgWrapper.implicitHeight
        onClicked: root.clicked()
    }
}
