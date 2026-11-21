import QtQuick
import QtQuick.Effects
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property real minWidth: 40
    property real minHeight: 40
    property real maxWidth: 3000
    property real maxHeight: 3000
    property real minAspect: 0.2
    property real maxAspect: 5.0
    property bool isRound: false

    property var maskPainter: null
    property string imagePath: (typeof model !== "undefined" && model && model.wImagePath) ? model.wImagePath : (parent && parent.wImagePath ? parent.wImagePath : "")

    onWidthChanged: maskCanvas.requestPaint()
    onHeightChanged: maskCanvas.requestPaint()
    onMaskPainterChanged: maskCanvas.requestPaint()

    Rectangle {
        anchors.fill: parent
        color: (root.imagePath === "" || srcImage.status !== Image.Ready) ? ThemeBackend.surface0 : "transparent"
        radius: Math.min(width, height) * 0.15

        BoundedImage {
            id: srcImage
            anchors.fill: parent
            source: root.imagePath !== "" ? (root.imagePath.startsWith("file://") ? root.imagePath : "file://" + root.imagePath) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            antialiasing: true
            allowAnimation: true
            playing: true
            visible: false
        }

        // Must stay visible: true so Qt6 Quick always runs Canvas.onPaint;
        // ShaderEffectSource with hideSource: true hides it from direct display.
        Canvas {
            id: maskCanvas
            anchors.fill: parent
            visible: true
            antialiasing: true
            renderStrategy: Canvas.Immediate

            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                if (width <= 0 || height <= 0) return;
                ctx.fillStyle = "#ffffff";
                if (typeof root.maskPainter === "function") {
                    root.maskPainter(ctx, width, height);
                } else {
                    ctx.fillRect(0, 0, width, height);
                }
            }

            Component.onCompleted: requestPaint()
        }

        ShaderEffectSource {
            id: maskSourceTex
            anchors.fill: parent
            sourceItem: maskCanvas
            hideSource: true
            live: true
            visible: false
        }

        MultiEffect {
            id: maskedEffect
            anchors.fill: parent
            source: srcImage
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: maskSourceTex
            visible: root.imagePath !== "" && srcImage.status === Image.Ready
        }

        Item {
            anchors.fill: parent
            visible: root.imagePath === "" || srcImage.status !== Image.Ready

            Text {
                anchors.centerIn: parent
                text: "󰋩"
                font.family: ThemeBackend.iconFont
                font.pixelSize: Math.max(16, Math.min(root.width, root.height) * 0.35)
                color: ThemeBackend.subtext0
            }
        }
    }
}
