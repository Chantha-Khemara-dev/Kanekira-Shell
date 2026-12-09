import QtQuick
import QtQuick.Layouts
import "../../"
import ".."
import "../../reusables"

Item {
    id: bottomChrome

    readonly property var widgetProxy: parent
    readonly property var preview: parent.preview
    readonly property var redactorMode: parent.redactorMode
    required property Item backdropItem
    property bool dragging: false

    function s(val) { return Scaler.s(val); }

    component PillSlider: Item {
        id: psRoot
        property real minVal: 0
        property real maxVal: 1
        property real value: 0.5
        property color accentColor: ThemeBackend.text
        property color bgColor: Qt.rgba(1, 1, 1, 0.14)
        signal moved(real val)
        implicitHeight: bottomChrome.s(24)

        readonly property real norm: maxVal > minVal ? Math.max(0, Math.min(1, (value - minVal) / (maxVal - minVal))) : 0

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: psRoot.bgColor
            clip: true

            Rectangle {
                width: Math.max(height, parent.width * psRoot.norm)
                height: parent.height
                radius: height / 2
                color: psRoot.accentColor
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function updateFromX(mx) {
                let ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                psRoot.moved(psRoot.minVal + ratio * (psRoot.maxVal - psRoot.minVal));
            }
            onPressed: mouse => updateFromX(mouse.x)
            onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
        }
    }

    property Item glassBackdropItem: backdropItem
    z: 40
    scale: (redactorMode && redactorMode.stageScale > 0.1) ? (1.0 / redactorMode.stageScale) : 1.0
    transformOrigin: posMode === 1 ? Item.Bottom : (posMode === 0 ? Item.Top : Item.Center)
    opacity: (widgetProxy.isSelected && !dragging) ? 1.0 : 0.0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 150 } }

    implicitWidth: chromeCard.implicitWidth
    implicitHeight: chromeCard.implicitHeight
    width: implicitWidth
    height: implicitHeight

    property bool sheetOpen: false
    property int sheetTab: 0 // 0=Widget, 1=Look, 2=Arrange

    Connections {
        target: widgetProxy
        function onIsSelectedChanged() {
            if (!widgetProxy.isSelected) bottomChrome.sheetOpen = false;
        }
    }

    readonly property var typeInfo: WidgetRegistry.types ? WidgetRegistry.types[widgetProxy.wType] : null
    readonly property string widgetTitle: (typeInfo && typeInfo.name) ? typeInfo.name : widgetProxy.wType
    readonly property string widgetIcon: (typeInfo && typeInfo.icon) ? typeInfo.icon : "󰀻"
    readonly property bool isLocked: Boolean(widgetProxy.isLocked)

    readonly property var defaultSize: widgetProxy.getDefaultSize(preview.item)
    readonly property real currentScaleRatio: defaultSize.w > 0 ? (widgetProxy.model.wWidth / defaultSize.w) : 1.0
    readonly property string sizeLabel: currentScaleRatio < 0.9 ? "Small" : (currentScaleRatio > 1.18 ? "Large" : "Medium")

    function applySizePreset(scaleVal) {
        let d = widgetProxy.getDefaultSize(preview.item);
        let nw = Math.round(d.w * scaleVal);
        let nh = Math.round(d.h * scaleVal);
        redactorMode.activeWidgetsModel.setProperty(widgetProxy.wIndex, "wWidth", nw);
        redactorMode.activeWidgetsModel.setProperty(widgetProxy.wIndex, "wHeight", nh);
        widgetProxy.finalizeSync();
    }

    function toggleLock() {
        let next = !bottomChrome.isLocked;
        redactorMode.setWidgetProperty("wLocked", next);
        if (next) bottomChrome.sheetOpen = false;
    }

    readonly property real limitY: (redactorMode.toolbar.opacity > 0.1 && !redactorMode.toolbarObscured) ? redactorMode.toolbar.y : redactorMode.safeHeight
    readonly property bool fitsAbove: (widgetProxy.y - widgetProxy.selectionGap - implicitHeight - s(10)) >= 0
    readonly property bool fitsBelow: (widgetProxy.y + widgetProxy.height + widgetProxy.selectionGap + implicitHeight + s(10)) <= limitY
    readonly property bool fitsRight: (widgetProxy.x + widgetProxy.width + widgetProxy.selectionGap + implicitWidth + s(10)) <= redactorMode.safeWidth
    readonly property bool fitsLeft: (widgetProxy.x - widgetProxy.selectionGap - implicitWidth - s(10)) >= 0

    readonly property int calculatedPosMode: {
        if (fitsAbove) return 1;
        if (fitsBelow) return 0;
        if (fitsRight) return 2;
        if (fitsLeft) return 3;
        return 4;
    }

    property int posMode: 1
    onCalculatedPosModeChanged: if (!dragging) posMode = calculatedPosMode
    Component.onCompleted: posMode = calculatedPosMode

    x: {
        if (posMode === 2) return widgetProxy.width + widgetProxy.selectionGap + s(8);
        if (posMode === 3) return -widgetProxy.selectionGap - implicitWidth - s(8);
        let idealX = (widgetProxy.width - implicitWidth) / 2;
        let screenX = widgetProxy.x + idealX;
        let clampedScreenX = Math.max(s(8), Math.min(redactorMode.safeWidth - implicitWidth - s(8), screenX));
        return clampedScreenX - widgetProxy.x;
    }

    y: {
        if (posMode === 1) return -widgetProxy.selectionGap - implicitHeight - s(10);
        if (posMode === 0) return widgetProxy.height + widgetProxy.selectionGap + s(10);
        if (posMode === 2 || posMode === 3) {
            let idealY = (widgetProxy.height - implicitHeight) / 2;
            let screenY = widgetProxy.y + idealY;
            return Math.max(s(8), Math.min(limitY - implicitHeight - s(8), screenY)) - widgetProxy.y;
        }
        return Math.min(limitY - implicitHeight - s(15), Math.max(s(15), widgetProxy.y + widgetProxy.height - implicitHeight - s(15))) - widgetProxy.y;
    }

    property var variantsList: WidgetRegistry.variantList(widgetProxy.wType)
    property bool hasVariants: variantsList.length > 1

    readonly property var currentRow: (redactorMode && redactorMode.activeWidgetsModel && widgetProxy
        && widgetProxy.wIndex >= 0 && widgetProxy.wIndex < redactorMode.activeWidgetsModel.count)
        ? redactorMode.activeWidgetsModel.get(widgetProxy.wIndex) : null

    readonly property real blurPercent: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wBlur : undefined;
        const v = Number(raw);
        return (raw === undefined || raw === null || raw === "" || isNaN(v)) ? 0 : Math.max(0, Math.min(100, v));
    }
    property real lastBlur: 100
    function setBlur(percent) {
        redactorMode.setWidgetProperty("wBlur", Math.round(Math.max(0, Math.min(100, percent))));
    }

    readonly property real glassPercent: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wGlass : undefined;
        const v = Number(raw);
        return (raw === undefined || raw === null || raw === "" || isNaN(v)) ? 0 : Math.max(0, Math.min(100, v));
    }
    property real lastGlass: 35
    function setGlass(percent) {
        redactorMode.setWidgetProperty("wGlass", Math.round(Math.max(0, Math.min(100, percent))));
    }
    function applyGlassToAll(percent) {
        const model = redactorMode.activeWidgetsModel;
        if (!model) return;
        const v = Math.round(Math.max(0, Math.min(100, percent)));
        const mon = redactorMode.redactorWindow.safeMonitorName;
        for (let i = 0; i < model.count; i++) {
            const id = String(model.get(i).wId);
            model.setProperty(i, "wGlass", v);
            WidgetSync.setProperty(mon, id, "wGlass", v);
        }
        redactorMode.commitHistory();
    }

    Component {
        id: defaultAdditionalButtonComponent
        IconButton {
            id: defBtn
            property var settingData: null
            size: s(28)
            cornerRadius: s(9)
            buttonIcon: (defBtn.settingData && defBtn.settingData.icon) ? defBtn.settingData.icon : ""
            iconFontSize: s((defBtn.settingData && defBtn.settingData.iconFontSize) ? Math.min(14, defBtn.settingData.iconFontSize) : 14)
            accentColor: Qt.rgba(1, 1, 1, 0.08)
            textColor: redactorMode.resolveThemeColor((defBtn.settingData && defBtn.settingData.textColor) ? defBtn.settingData.textColor : "mauve")
            onClicked: {
                if (defBtn.settingData && defBtn.settingData.action) {
                    redactorMode.handleAdditionalAction(defBtn.settingData.action, widgetProxy.wIndex, widgetProxy.wId, widgetProxy);
                }
            }
        }
    }

    // ── Floating Capsule Pill (like iRiS Screenshots 1, 2, 3) ──
    Rectangle {
        id: chromeCard
        implicitWidth: pillRow.implicitWidth + s(12)
        implicitHeight: s(40)
        radius: height / 2
        color: chromeGlass.active ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)

        GlassFill {
            id: chromeGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.crust
            tintAmount: 0.78
        }

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: s(6)

            // Locked icon prefix (Screenshot 3)
            Text {
                visible: bottomChrome.isLocked
                leftPadding: s(6)
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(14)
                color: ThemeBackend.subtext0
                text: "󰌾"
            }

            // Widget title
            Text {
                leftPadding: bottomChrome.isLocked ? s(2) : s(8)
                rightPadding: s(4)
                text: bottomChrome.widgetTitle
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(12)
                font.bold: true
                color: ThemeBackend.text
            }

            // Locked blue unlock circle (Screenshot 3)
            Rectangle {
                visible: bottomChrome.isLocked
                width: s(30)
                height: s(30)
                radius: width / 2
                color: lockUnlockMa.containsMouse ? Qt.lighter(ThemeBackend.blue, 1.1) : ThemeBackend.blue
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(14)
                    color: ThemeBackend.crust
                    text: "󰌾"
                }
                MouseArea {
                    id: lockUnlockMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.toggleLock()
                }
            }

            // Unlocked controls (Screenshots 1 & 2)
            Rectangle {
                visible: !bottomChrome.isLocked
                implicitWidth: sizeGroupRow.implicitWidth + s(6)
                implicitHeight: s(30)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    id: sizeGroupRow
                    anchors.centerIn: parent
                    spacing: s(2)

                    Repeater {
                        model: [
                            { key: "Small", scale: 0.8, icon: "󰝣" },
                            { key: "Medium", scale: 1.0, icon: "󰜦" },
                            { key: "Large", scale: 1.35, icon: "󰕰" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: bottomChrome.sizeLabel === modelData.key
                            implicitWidth: s(30)
                            implicitHeight: s(24)
                            radius: height / 2
                            color: active ? ThemeBackend.text : (szPillMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
                            Text {
                                anchors.centerIn: parent
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(13)
                                color: active ? ThemeBackend.crust : ThemeBackend.text
                                text: modelData.icon
                            }
                            MouseArea {
                                id: szPillMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.applySizePreset(modelData.scale)
                            }
                        }
                    }
                }
            }

            // Bring to front (Layers)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(30); height: s(30); radius: width / 2
                color: layerMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.text; text: "󰔨"
                }
                MouseArea {
                    id: layerMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: widgetProxy.bringToFront()
                }
            }

            // Lock button
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(30); height: s(30); radius: width / 2
                color: lockMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.text; text: "󰌾"
                }
                MouseArea {
                    id: lockMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.toggleLock()
                }
            }

            // Remove (minus circle)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(30); height: s(30); radius: width / 2
                color: rmMa.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.28) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(15)
                    color: rmMa.containsMouse ? ThemeBackend.red : ThemeBackend.text
                    text: "󰍴"
                }
                MouseArea {
                    id: rmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: redactorMode.removeWidget(widgetProxy.wId)
                }
            }

            // Settings sheet toggle (white circle like Screenshot 1 & 2)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(30); height: s(30); radius: width / 2
                color: bottomChrome.sheetOpen ? ThemeBackend.blue : (tuneMa.containsMouse ? Qt.lighter(ThemeBackend.text, 1.05) : ThemeBackend.text)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.crust; text: "󰒓"
                }
                MouseArea {
                    id: tuneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.sheetOpen = !bottomChrome.sheetOpen
                }
            }
        }
    }

    // ── iRiS-Style 3-Tab Settings Sheet (Screenshot 4) ──
    Rectangle {
        id: settingsSheet
        visible: bottomChrome.sheetOpen && !bottomChrome.isLocked
        width: s(310)
        height: sheetCol.implicitHeight + s(28)
        radius: s(20)
        color: sheetGlass.active ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        z: 60

        // Keep the sheet fully on screen, glued to the widget: prefer its
        // right side, then its left, else clamp centered. Placement is
        // done empirically in scene (window) coordinates via mapToItem(),
        // then converted back to sheet-local units by the measured
        // scene/local ratio. This avoids hand-inverting the stacked
        // transforms above the sheet (desktopStage scale about its
        // top-center origin + bottomChrome inverse scale about its own
        // origin), whose algebra kept landing the sheet shifted — the
        // measured mapping converges in one correction regardless.
        function snapToScreen() {
            if (!visible || !widgetProxy || !redactorMode) return;
            // Scene rects measured through the real transform chain.
            let wTl = widgetProxy.mapToItem(null, 0, 0);
            let wTr = widgetProxy.mapToItem(null, widgetProxy.width, 0);
            let wBl = widgetProxy.mapToItem(null, 0, widgetProxy.height);
            let wBr = widgetProxy.mapToItem(null, widgetProxy.width, widgetProxy.height);
            let wLeft = Math.min(wTl.x, wTr.x, wBl.x, wBr.x);
            let wRight = Math.max(wTl.x, wTr.x, wBl.x, wBr.x);
            let wTop = Math.min(wTl.y, wTr.y, wBl.y, wBr.y);
            let winTl = redactorMode.mapToItem(null, 0, 0);
            let sTl = settingsSheet.mapToItem(null, 0, 0);
            let sTr = settingsSheet.mapToItem(null, settingsSheet.width, 0);
            let sBl = settingsSheet.mapToItem(null, 0, settingsSheet.height);
            let sW = Math.abs(sTr.x - sTl.x);
            let sH = Math.abs(sBl.y - sTl.y);
            if (sW <= 0 || sH <= 0) return;

            // The sheet lives inside stageClipContainer, whose layer is
            // masked to the scaled desktop card — anything past the card
            // edge is clipped away (the card right edge sits ~10% inside
            // the screen, hence a correctly-placed sheet still looked cut
            // off at a hard vertical edge). So clamp to the CARD's scene
            // rect, not the window's: desktopStage is scaled by
            // stageScale about its top-center origin and offset by
            // s(10)*stageProgress, with size = redactorMode size.
            let sScale = (redactorMode.stageScale > 0.1) ? redactorMode.stageScale : 1.0;
            let originX = redactorMode.width / 2;
            let cardL = winTl.x + originX + sScale * (0 - originX);
            let cardR = winTl.x + originX + sScale * (redactorMode.width - originX);
            let cardT = winTl.y + s(10) * redactorMode.stageProgress;
            let cardB = cardT + sScale * redactorMode.height;

            let gap = s(14);
            let desiredX;
            let rightX = wRight + gap;
            let leftX = wLeft - gap - sW;
            if (rightX + sW <= cardR - s(12)) {
                desiredX = rightX;
            } else if (leftX >= cardL + s(12)) {
                desiredX = leftX;
            } else {
                desiredX = Math.max(cardL + s(12), Math.min(cardR - sW - s(12), (wLeft + wRight - sW) / 2));
            }
            let maxY = Math.max(cardT + s(12), cardB - sH - s(12));
            let desiredY = Math.max(cardT + s(12), Math.min(maxY, wTop));

            // Scene px -> sheet-local units (measured ratio), then nudge.
            settingsSheet.x += (desiredX - sTl.x) * (settingsSheet.width / sW);
            settingsSheet.y += (desiredY - sTl.y) * (settingsSheet.height / sH);
        }

        onVisibleChanged: if (visible) snapToScreen()

        Timer {
            interval: 16
            repeat: true
            running: settingsSheet.visible
            onTriggered: settingsSheet.snapToScreen()
        }

        GlassFill {
            id: sheetGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.crust
            tintAmount: 0.80
        }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: sheetCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: s(14)
            spacing: s(12)

            // Header: Icon badge + subtitle + title + close
            RowLayout {
                Layout.fillWidth: true
                spacing: s(10)

                Rectangle {
                    width: s(36); height: s(36); radius: s(10)
                    color: ThemeBackend.peach
                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(18)
                        color: ThemeBackend.crust
                        text: bottomChrome.widgetIcon
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(1)
                    Text {
                        text: bottomChrome.sizeLabel + " · Serpantinum"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        color: ThemeBackend.subtext0
                    }
                    Text {
                        text: bottomChrome.widgetTitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(15)
                        font.bold: true
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    width: s(28); height: s(28); radius: width / 2
                    color: sheetCloseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)
                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12)
                        color: ThemeBackend.text
                        text: "✕"
                    }
                    MouseArea {
                        id: sheetCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: bottomChrome.sheetOpen = false
                    }
                }
            }

            // Segmented Tabs: Widget | Look | Arrange
            Rectangle {
                Layout.fillWidth: true
                height: s(32)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: s(3)
                    spacing: s(2)

                    Repeater {
                        model: ["Widget", "Look", "Arrange"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool active: bottomChrome.sheetTab === index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: height / 2
                            color: active ? ThemeBackend.text : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.bold: true
                                color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.sheetTab = index
                            }
                        }
                    }
                }
            }

            // ── TAB 0: Widget ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(10)
                visible: bottomChrome.sheetTab === 0

                Text {
                    text: "Size"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(11)
                    color: ThemeBackend.subtext0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    Repeater {
                        model: [
                            { key: "Small", scale: 0.8, icon: "󰝣" },
                            { key: "Medium", scale: 1.0, icon: "󰜦" },
                            { key: "Large", scale: 1.35, icon: "󰕰" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: bottomChrome.sizeLabel === modelData.key
                            Layout.fillWidth: true
                            height: s(58)
                            radius: s(12)
                            color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.06)

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: s(4)
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(18)
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    text: modelData.icon
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.bold: true
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    text: modelData.key
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.applySizePreset(modelData.scale)
                            }
                        }
                    }
                }

                // 01 Scale
                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(8)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Scale"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    PillSlider {
                        Layout.preferredWidth: s(120)
                        minVal: 0.5; maxVal: 1.8
                        value: Math.max(0.5, Math.min(1.8, bottomChrome.currentScaleRatio))
                        accentColor: ThemeBackend.text
                        bgColor: Qt.rgba(1, 1, 1, 0.14)
                        onMoved: val => bottomChrome.applySizePreset(val)
                    }
                    Text {
                        text: Math.round(bottomChrome.currentScaleRatio * 100) + "%"
                        font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text
                    }
                }

                // 02 Face / Variant
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    visible: bottomChrome.hasVariants
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(6)
                        Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Face"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: s(4)
                        Repeater {
                            model: bottomChrome.variantsList
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: widgetProxy.wVariant === modelData.id
                                implicitWidth: vTxt.implicitWidth + s(14)
                                height: s(24)
                                radius: height / 2
                                color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.08)
                                Text {
                                    id: vTxt; anchors.centerIn: parent
                                    text: modelData.label || modelData.id
                                    font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetProxy.applyVariant(modelData.id)
                                }
                            }
                        }
                    }
                }

                // Additional widget-specific actions (e.g. Pick Image, Edit Text)
                Flow {
                    Layout.fillWidth: true
                    spacing: s(6)
                    visible: topAddRep.count > 0 || botAddRep.count > 0
                    Repeater {
                        id: topAddRep
                        model: WidgetRegistry.additionalSettings(widgetProxy.wType, "top", widgetProxy.wVariant)
                        delegate: RedactorSettingLoader {
                            ownerProxy: widgetProxy; faceLoader: preview; ownerRedactor: redactorMode; defaultComponent: defaultAdditionalButtonComponent
                        }
                    }
                    Repeater {
                        id: botAddRep
                        model: WidgetRegistry.additionalSettings(widgetProxy.wType, "bottom", widgetProxy.wVariant)
                        delegate: RedactorSettingLoader {
                            ownerProxy: widgetProxy; faceLoader: preview; ownerRedactor: redactorMode; defaultComponent: defaultAdditionalButtonComponent
                        }
                    }
                }
            }

            // ── TAB 1: Look ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(10)
                visible: bottomChrome.sheetTab === 1

                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Opacity"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    PillSlider {
                        Layout.preferredWidth: s(120); minVal: 0.1; maxVal: 1.0; value: widgetProxy.wOpacity
                        accentColor: ThemeBackend.blue; bgColor: Qt.rgba(1, 1, 1, 0.14)
                        onMoved: val => redactorMode.setWidgetProperty("wOpacity", val)
                    }
                    Text { text: Math.round(widgetProxy.wOpacity * 100) + "%"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Frost"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    PillSlider {
                        Layout.preferredWidth: s(120); minVal: 0; maxVal: 100; value: bottomChrome.blurPercent
                        accentColor: ThemeBackend.mauve; bgColor: Qt.rgba(1, 1, 1, 0.14)
                        onMoved: val => bottomChrome.setBlur(val)
                    }
                    Text { text: Math.round(bottomChrome.blurPercent) + "%"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "03"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Glass"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    PillSlider {
                        Layout.preferredWidth: s(120); minVal: 0; maxVal: 100; value: bottomChrome.glassPercent
                        accentColor: ThemeBackend.green; bgColor: Qt.rgba(1, 1, 1, 0.14)
                        onMoved: val => bottomChrome.setGlass(val)
                    }
                    Text { text: Math.round(bottomChrome.glassPercent) + "%"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text }
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: s(30)
                    cornerRadius: s(10)
                    buttonIcon: "󰌨"
                    buttonText: "Apply Glass to All"
                    textFontSize: s(11)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.text
                    onClicked: bottomChrome.applyGlassToAll(bottomChrome.glassPercent)
                }
            }

            // ── TAB 2: Arrange ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(8)
                visible: bottomChrome.sheetTab === 2

                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Layer"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    ClickButton {
                        implicitHeight: s(28); cornerRadius: s(14); horizontalPadding: s(12)
                        buttonIcon: "󰔨"; buttonText: "Bring to Front"; textFontSize: s(11)
                        accentColor: Qt.rgba(1, 1, 1, 0.08); textColor: ThemeBackend.text
                        onClicked: widgetProxy.bringToFront()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Rotate"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    ClickButton {
                        implicitHeight: s(28); cornerRadius: s(14); horizontalPadding: s(12)
                        buttonIcon: "󰑖"; buttonText: Math.round(widgetProxy.wRotation) + "°"; textFontSize: s(11)
                        accentColor: Qt.rgba(1, 1, 1, 0.08); textColor: ThemeBackend.text
                        onClicked: widgetProxy.rotateWidget()
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: s(32)
                    cornerRadius: s(10)
                    buttonIcon: "󰆴"
                    buttonText: "Remove Widget"
                    textFontSize: s(11)
                    accentColor: Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.22)
                    textColor: ThemeBackend.red
                    onClicked: redactorMode.removeWidget(widgetProxy.wId)
                }
            }
        }
    }
}
