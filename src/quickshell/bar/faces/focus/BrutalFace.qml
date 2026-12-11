import QtQuick
import "../../../"

Item {
    id: face
    property var widget: null

    readonly property bool isVertical: widget ? widget.isVertical : false
    readonly property bool isCompact: widget ? widget.isCompact : false
    readonly property bool isPreview: widget ? widget.isPreview : false
    readonly property bool isSolid: widget ? widget.isSolid : false
    readonly property bool distinctPills: widget ? widget.distinctPills : false
    readonly property var barWindow: widget ? widget.barWindow : null
    readonly property string displayText: widget ? widget.displayText : ""
    readonly property real maxLength: widget ? widget.maxLength : 300
    readonly property color accent: widget ? widget.moduleAccent : "#ff6b6b"
    readonly property bool shouldAnimate: visible && (!widget || (widget.moduleActive && widget.isFocused && (!barWindow || barWindow.visible !== false)))

    function s(v) {
        return widget ? widget.s(v) : v;
    }

    // Neo-Brutalism design tokens
    readonly property color inkColor: "#141417"
    readonly property color creamFill: hoverMouse.containsMouse ? "#ffffff" : "#fff8f0"
    readonly property color iconSegmentFill: hoverMouse.containsMouse ? Qt.lighter(accent, 1.07) : accent
    readonly property color iconStrokeColor: ThemeBackend.onColor(accent)

    readonly property real outerPad: (isSolid && !distinctPills) ? s(2) : s(isCompact ? 3 : 4)
    readonly property real shadowOffset: Math.max(2, Math.round(s(isCompact ? 2 : 3)))
    readonly property real liftSpace: 1
    readonly property real extraSpace: shadowOffset + liftSpace
    readonly property real borderSize: Math.max(1.6, s(2))
    readonly property real cornerRadius: s(isCompact ? 6 : 7)
    readonly property real inset: borderSize * 0.5
    readonly property real innerRadius: Math.max(1, cornerRadius - inset)

    readonly property real capsuleThick: s(isCompact ? 24 : 26)
    readonly property real iconSegSize: s(isCompact ? 24 : 27)
    readonly property real textLeadPad: s(isCompact ? 7 : 9)
    readonly property real textTailPad: s(isCompact ? 9 : 11)

    readonly property real maxPlateLen: Math.max(capsuleThick, maxLength - outerPad * 2 - extraSpace)
    readonly property real maxTextLen: Math.max(0, maxPlateLen - iconSegSize - textLeadPad - textTailPad)
    readonly property real textLen: Math.min(maxTextLen, Math.ceil(Math.max(titleMetrics.advanceWidth, titleMetrics.width)) + s(2))
    readonly property real plateLen: Math.min(maxPlateLen, iconSegSize + textLeadPad + textLen + textTailPad)
    readonly property real totalLength: Math.min(maxLength, plateLen + extraSpace + outerPad * 2)
    readonly property real crossTotal: capsuleThick + extraSpace + s(2)

    implicitWidth: isVertical ? crossTotal : totalLength
    implicitHeight: isVertical ? totalLength : crossTotal

    property real sparkleSpin: 0.0
    property string shownText: displayText

    Behavior on sparkleSpin {
        SpringAnimation { spring: 5.0; damping: 0.52; mass: 1.0; epsilon: 0.05 }
    }

    SequentialAnimation {
        id: textSwapAnim
        NumberAnimation { target: titleLabel; property: "opacity"; to: 0.0; duration: 75; easing.type: Easing.OutQuad }
        ScriptAction { script: face.shownText = face.displayText }
        NumberAnimation { target: titleLabel; property: "opacity"; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
    }

    onDisplayTextChanged: {
        if (shownText === "" || displayText === "") {
            shownText = displayText;
            return;
        }
        sparkleSpin += 90.0;
        if (!isVertical) {
            textSwapAnim.restart();
        } else {
            shownText = displayText;
        }
    }

    Timer {
        interval: 4200
        repeat: true
        running: face.isPreview && face.shouldAnimate
        onTriggered: face.sparkleSpin += 90.0
    }

    TextMetrics {
        id: titleMetrics
        font.family: face.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
        font.pixelSize: face.s(face.isCompact ? 10.5 : 11.5)
        font.weight: Font.Black
        text: face.displayText
    }

    Item {
        id: capsule
        anchors.centerIn: parent
        width: (face.isVertical ? face.capsuleThick : face.plateLen) + face.extraSpace
        height: (face.isVertical ? face.plateLen : face.capsuleThick) + face.extraSpace

        Behavior on width {
            enabled: !face.isVertical && (face.barWindow ? (face.barWindow.startupCascadeFinished && !face.barWindow.positionChanging) : true)
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        Behavior on height {
            enabled: face.isVertical && (face.barWindow ? (face.barWindow.startupCascadeFinished && !face.barWindow.positionChanging) : true)
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }

        readonly property real plateW: Math.max(0, width - face.extraSpace)
        readonly property real plateH: Math.max(0, height - face.extraSpace)
        readonly property real plateShift: hoverMouse.pressed
            ? (face.liftSpace + face.shadowOffset)
            : (hoverMouse.containsMouse ? 0 : face.liftSpace)

        // Hard drop shadow (គ្មាន Blur)
        Rectangle {
            x: face.liftSpace + face.shadowOffset
            y: face.liftSpace + face.shadowOffset
            width: capsule.plateW
            height: capsule.plateH
            radius: face.cornerRadius
            color: face.inkColor
        }

        // Main Neo-Brutal segmented plate
        Item {
            id: plate
            x: capsule.plateShift
            y: capsule.plateShift
            width: capsule.plateW
            height: capsule.plateH

            Behavior on x { NumberAnimation { duration: hoverMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: hoverMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }

            // ផ្ទៃពណ៌គ្រីមសម្រាប់ផ្នែកចំណងជើង
            Rectangle {
                anchors.fill: parent
                anchors.margins: face.inset
                radius: face.innerRadius
                color: face.creamFill
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            // ផ្ទៃពណ៌ Accent សម្រាប់ផ្នែក Icon (ជ្រុងក្រៅមូល ជ្រុងជាប់ខ្សែខណ្ឌត្រង់ ៩០ ដឺក្រេ)
            Item {
                anchors.fill: parent
                anchors.margins: face.inset

                readonly property real segW: face.isVertical ? width : Math.max(0, face.iconSegSize - face.inset)
                readonly property real segH: face.isVertical ? Math.max(0, face.iconSegSize - face.inset) : height

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.segW
                    height: parent.segH
                    radius: face.innerRadius
                    color: face.iconSegmentFill
                    Behavior on color { ColorAnimation { duration: 130 } }
                }

                Rectangle {
                    x: face.isVertical ? 0 : Math.min(parent.segW * 0.5, face.innerRadius)
                    y: face.isVertical ? Math.min(parent.segH * 0.5, face.innerRadius) : 0
                    width: face.isVertical ? parent.segW : Math.max(0, parent.segW - x)
                    height: face.isVertical ? Math.max(0, parent.segH - y) : parent.segH
                    color: face.iconSegmentFill
                    Behavior on color { ColorAnimation { duration: 130 } }
                }
            }

            // ខ្សែខ្មៅខណ្ឌកណ្ដាលរវាង Icon និង ចំណងជើង
            Rectangle {
                x: face.isVertical ? 0 : (face.iconSegSize - face.borderSize * 0.5)
                y: face.isVertical ? (face.iconSegSize - face.borderSize * 0.5) : 0
                width: face.isVertical ? parent.width : face.borderSize
                height: face.isVertical ? face.borderSize : parent.height
                color: face.inkColor
            }

            // Sparkle vector icon (ដូចរូបគំរូ និងវិលពេលប្ដូរផ្ទាំងកម្មវិធី)
            Item {
                x: 0
                y: 0
                width: face.isVertical ? parent.width : face.iconSegSize
                height: face.isVertical ? face.iconSegSize : parent.height

                Canvas {
                    id: sparkleCanvas
                    anchors.centerIn: parent
                    width: Math.round(face.capsuleThick * 0.64)
                    height: width
                    antialiasing: true
                    rotation: face.sparkleSpin

                    property color strokeColor: face.iconStrokeColor

                    function cssColor(c) {
                        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
                    }

                    onStrokeColorChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        ctx.clearRect(0, 0, width, height);

                        const sc = Math.min(width, height) / 24.0;
                        ctx.save();
                        ctx.translate((width - 24 * sc) / 2, (height - 24 * sc) / 2);
                        ctx.scale(sc, sc);

                        const col = cssColor(strokeColor);
                        ctx.strokeStyle = col;
                        ctx.fillStyle = col;
                        ctx.lineWidth = 2.1;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";

                        ctx.beginPath();
                        ctx.moveTo(10.5, 5.0);
                        ctx.quadraticCurveTo(10.5, 12.8, 18.2, 12.8);
                        ctx.quadraticCurveTo(10.5, 12.8, 10.5, 20.6);
                        ctx.quadraticCurveTo(10.5, 12.8, 2.8, 12.8);
                        ctx.quadraticCurveTo(10.5, 12.8, 10.5, 5.0);
                        ctx.closePath();
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.moveTo(18.3, 4.3);
                        ctx.lineTo(18.3, 8.1);
                        ctx.moveTo(16.4, 6.2);
                        ctx.lineTo(20.2, 6.2);
                        ctx.stroke();

                        ctx.beginPath();
                        ctx.arc(4.8, 19.0, 1.15, 0, Math.PI * 2);
                        ctx.fill();

                        ctx.restore();
                    }
                }
            }

            // ផ្នែកចំណងជើងផ្ទាំងកម្មវិធី
            Item {
                id: textClip
                x: face.isVertical ? 0 : (face.iconSegSize + face.textLeadPad)
                y: face.isVertical ? (face.iconSegSize + face.textLeadPad) : 0
                width: face.isVertical ? parent.width : Math.max(0, parent.width - x - face.textTailPad)
                height: face.isVertical ? Math.max(0, parent.height - y - face.textTailPad) : parent.height
                clip: true

                Item {
                    id: rotator
                    anchors.centerIn: parent
                    width: face.isVertical ? textClip.height : textClip.width
                    height: face.isVertical ? textClip.width : textClip.height
                    rotation: face.isVertical ? 90 : 0

                    Text {
                        id: titleLabel
                        text: face.shownText
                        font.family: face.isVertical ? Qt.application.font.family : ThemeBackend.fontFamily
                        font.pixelSize: face.s(face.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        color: face.inkColor
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: rotator.width
                        elide: Text.ElideRight
                    }
                }
            }

            // ស៊ុមខ្មៅក្រាស់ព័ទ្ធជុំវិញខាងលើគេបង្អស់
            Rectangle {
                anchors.fill: parent
                radius: face.cornerRadius
                color: "transparent"
                border.width: face.borderSize
                border.color: face.inkColor
            }
        }

        MouseArea {
            id: hoverMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (face.widget) face.widget.togglePanel("applauncher")
        }
    }
}