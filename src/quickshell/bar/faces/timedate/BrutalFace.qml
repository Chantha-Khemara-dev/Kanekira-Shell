import QtQuick
import "../../../"

Item {
    id: root
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false
    readonly property bool isCompact: widget ? Boolean(widget.isCompact) : false
    readonly property bool showDate: (widget && widget.showDate !== undefined) ? Boolean(widget.showDate) : true
    readonly property bool showIcon: !isVertical

    function sc(val) {
        if (widget && typeof widget.s === "function") return widget.s(val);
        if (typeof Scaler !== "undefined" && typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }
    function px(val) { return Math.round(sc(val)); }

    function openCalendar() {
        if (widget && typeof widget.togglePanel === "function") {
            widget.togglePanel("calendar");
        } else if (typeof Caching !== "undefined" && typeof Caching.dispatchCommand === "function") {
            Caching.dispatchCommand("toggle", "calendar", "");
        }
    }

    // ---------- ទិន្នន័យ ----------
    function pick(a, b, fallback) {
        if (a !== undefined && a !== null && String(a) !== "") return String(a);
        if (b !== undefined && b !== null && String(b) !== "") return String(b);
        return fallback;
    }
    readonly property var dt: typeof DateTime !== "undefined" ? DateTime : null

    readonly property string timeStr: pick(widget ? widget.timeStr : null, dt ? dt.time : null, "12:30")
    readonly property string dayStr: pick(widget ? widget.dayStr : null, dt ? dt.day : null, "18")
    readonly property string monthStr: pick(widget ? widget.monthStr : null, dt ? dt.monthShort : null, "SEP").toUpperCase()
    readonly property string dateStr: pick(widget ? widget.dateStr : null, null, dayStr + " " + monthStr).toUpperCase()

    // ---------- Design tokens (ពណ៌តាមរូបគំរូ) ----------
    readonly property color ink: "#1a1a1a"
    readonly property color coral: "#ff6b6b"
    readonly property color yellow: "#ffe66d"
    readonly property color teal: "#4ecdc4"

    // ប្រើ Space Grotesk បើមានដំឡើង
    readonly property string uiFont: Qt.fontFamilies().indexOf("Space Grotesk") >= 0
        ? "Space Grotesk" : ThemeBackend.fontFamily

    readonly property int border: Math.max(2, px(2))
    readonly property int shadow: Math.max(2, px(isCompact ? 2 : 3))
    readonly property int lift: 1
    readonly property int radius: px(isCompact ? 7 : 9)
    readonly property int inner: Math.max(1, radius - border)
    readonly property int hPad: px(isCompact ? 9 : 12)
    readonly property int segH: px(isCompact ? 27 : 32) - border * 2

    readonly property int vSegW: Math.max(
        px(isCompact ? 28 : 32),
        Math.ceil(Math.max(timeText.implicitWidth,
                           showDate ? dayText.implicitWidth : 0,
                           showDate ? monthText.implicitWidth : 0)) + px(8))

    readonly property real plateW: grid.implicitWidth + border * 2
    readonly property real plateH: grid.implicitHeight + border * 2

    implicitWidth: plateW + shadow + lift
    implicitHeight: plateH + shadow + lift

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler {
        id: tap
        onTapped: root.openCalendar()
    }

    // ស្រមោលរឹង
    Rectangle {
        x: root.lift + root.shadow
        y: root.lift + root.shadow
        width: root.plateW
        height: root.plateH
        radius: root.radius
        color: root.ink
    }

    // ផ្ទៃខ្មៅខាងក្រោយ = ស៊ុម + ខ្សែខណ្ឌ
    Rectangle {
        id: plate
        // hover = លោតឡើង, ចុច = សង្កត់ចូលស្រមោល
        readonly property int pos: tap.pressed ? root.lift + root.shadow : (hover.hovered ? 0 : root.lift)
        x: pos
        y: pos
        width: root.plateW
        height: root.plateH
        radius: root.radius
        color: root.ink

        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }

        Grid {
            id: grid
            x: root.border
            y: root.border
            columns: root.isVertical ? 1 : 3
            spacing: root.border

            // 1. ប្រអប់ icon នាឡិកា (តែផ្ដេក)
            Rectangle {
                visible: root.showIcon
                width: root.segH + root.px(4)
                height: root.segH
                color: root.coral
                topLeftRadius: root.inner
                bottomLeftRadius: root.inner

                Rectangle {
                    id: face
                    anchors.centerIn: parent
                    width: root.px(isCompactSize)
                    height: width
                    radius: width / 2
                    color: "#ffffff"
                    border.width: Math.max(1, root.px(1.5))
                    border.color: root.ink
                    antialiasing: true

                    readonly property int isCompactSize: root.isCompact ? 14 : 17
                    readonly property int hand: Math.max(1, root.px(1.5))

                    Rectangle { // ទ្រនិចបញ្ឈរ
                        x: (face.width - width) / 2
                        y: face.height * 0.22
                        width: face.hand
                        height: face.height * 0.28 + face.hand / 2
                        color: root.ink
                    }
                    Rectangle { // ទ្រនិចផ្ដេក
                        x: (face.width - face.hand) / 2
                        y: (face.height - height) / 2
                        width: face.width * 0.28
                        height: face.hand
                        color: root.ink
                    }
                }
            }

            // 2. ម៉ោង
            Rectangle {
                width: root.isVertical ? root.vSegW : Math.ceil(timeText.implicitWidth) + root.hPad * 2
                height: root.isVertical ? root.px(root.isCompact ? 20 : 24) : root.segH
                color: root.yellow
                topLeftRadius: root.isVertical ? root.inner : 0
                topRightRadius: (root.isVertical || !root.showDate) ? root.inner : 0
                bottomLeftRadius: (root.isVertical && !root.showDate) ? root.inner : 0
                bottomRightRadius: !root.showDate ? root.inner : 0

                Text {
                    id: timeText
                    anchors.centerIn: parent
                    text: root.timeStr
                    color: root.ink
                    font.family: root.uiFont
                    font.pixelSize: root.px(root.isVertical ? (root.isCompact ? 10 : 11)
                                                            : (root.isCompact ? 13 : 15))
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 } // លេខទទឹងស្មើគ្នា មិនញ័រពេលប្ដូរ
                }
            }

            // 3. កាលបរិច្ឆេទ
            Rectangle {
                visible: root.showDate
                width: root.isVertical ? root.vSegW : Math.ceil(dateText.implicitWidth) + root.hPad * 2
                height: root.isVertical ? root.px(root.isCompact ? 28 : 32) : root.segH
                color: root.teal
                topRightRadius: root.isVertical ? 0 : root.inner
                bottomLeftRadius: root.isVertical ? root.inner : 0
                bottomRightRadius: root.inner

                Text {
                    id: dateText
                    visible: !root.isVertical
                    anchors.centerIn: parent
                    text: root.dateStr
                    color: root.ink
                    font.family: root.uiFont
                    font.pixelSize: root.px(root.isCompact ? 11 : 12)
                    font.weight: Font.Bold
                    font.letterSpacing: 0.5
                }

                Column {
                    visible: root.isVertical
                    anchors.centerIn: parent

                    Text {
                        id: dayText
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.dayStr
                        color: root.ink
                        font.family: root.uiFont
                        font.pixelSize: root.px(root.isCompact ? 11 : 13)
                        font.weight: Font.Bold
                    }
                    Text {
                        id: monthText
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.monthStr
                        color: root.ink
                        font.family: root.uiFont
                        font.pixelSize: root.px(root.isCompact ? 8 : 9)
                        font.weight: Font.Bold
                    }
                }
            }
        }
    }
}