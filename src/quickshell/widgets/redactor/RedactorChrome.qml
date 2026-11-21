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

    property Item glassBackdropItem: backdropItem
    z: 40
    opacity: (widgetProxy.isSelected && !dragging) ? 1.0 : 0.0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 150 } }

    implicitWidth: chromeCard.implicitWidth
    implicitHeight: chromeCard.implicitHeight
    width: implicitWidth
    height: implicitHeight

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

    readonly property real limitY: (redactorMode.toolbar.opacity > 0.1 && !redactorMode.toolbarObscured) ? redactorMode.toolbar.y : redactorMode.safeHeight

    readonly property bool fitsBelow: (widgetProxy.y + widgetProxy.height + widgetProxy.selectionGap + implicitHeight + s(8)) <= limitY
    readonly property bool fitsAbove: (widgetProxy.y - widgetProxy.selectionGap - implicitHeight - s(8)) >= 0
    readonly property bool fitsRight: (widgetProxy.x + widgetProxy.width + widgetProxy.selectionGap + implicitWidth + s(8)) <= redactorMode.safeWidth
    readonly property bool fitsLeft: (widgetProxy.x - widgetProxy.selectionGap - implicitWidth - s(8)) >= 0

    readonly property int calculatedPosMode: {
        if (fitsBelow) return 0;
        if (fitsAbove) return 1;
        if (fitsRight) return 2;
        if (fitsLeft) return 3;
        return 4;
    }

    property int posMode: 0

    onCalculatedPosModeChanged: {
        if (!dragging) posMode = calculatedPosMode;
    }
    Component.onCompleted: posMode = calculatedPosMode

    x: {
        if (posMode === 2) {
            return widgetProxy.width + widgetProxy.selectionGap + s(8);
        } else if (posMode === 3) {
            return -widgetProxy.selectionGap - implicitWidth - s(8);
        } else {
            let idealX = (widgetProxy.width - implicitWidth) / 2;
            let screenX = widgetProxy.x + idealX;
            let clampedScreenX = Math.max(s(8), Math.min(redactorMode.safeWidth - implicitWidth - s(8), screenX));
            return clampedScreenX - widgetProxy.x;
        }
    }

    y: {
        if (posMode === 0) {
            return widgetProxy.height + widgetProxy.selectionGap + s(8);
        } else if (posMode === 1) {
            return -widgetProxy.selectionGap - implicitHeight - s(8);
        } else if (posMode === 2 || posMode === 3) {
            let idealY = (widgetProxy.height - implicitHeight) / 2;
            let screenY = widgetProxy.y + idealY;
            let clampedScreenY = Math.max(s(8), Math.min(limitY - implicitHeight - s(8), screenY));
            return clampedScreenY - widgetProxy.y;
        } else {
            let screenY = Math.min(limitY - implicitHeight - s(15), Math.max(s(15), widgetProxy.y + widgetProxy.height - implicitHeight - s(15)));
            return screenY - widgetProxy.y;
        }
    }

    property var variantsList: WidgetRegistry.variantList(widgetProxy.wType)
    property bool hasVariants: variantsList.length > 1

    // ── Unified Compact Glass Inspector Card ──
    Rectangle {
        id: chromeCard
        implicitWidth: Math.max(s(356), cardCol.implicitWidth + s(20))
        implicitHeight: cardCol.implicitHeight + s(20)
        radius: s(16)
        color: chromeGlass.active ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.90)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)

        GlassFill {
            id: chromeGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.crust
            tintAmount: 0.72
        }

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: s(10)
            spacing: s(8)

            // ── Row 1: Compact Metrics + Quick Actions ──
            RowLayout {
                Layout.fillWidth: true
                spacing: s(5)

                Rectangle {
                    implicitWidth: dimText.implicitWidth + s(14)
                    implicitHeight: s(28)
                    radius: s(9)
                    color: Qt.rgba(1, 1, 1, 0.07)

                    Text {
                        id: dimText
                        anchors.centerIn: parent
                        text: {
                            let w = Math.round(widgetProxy.model.wWidth);
                            let h = Math.round(widgetProxy.model.wHeight);
                            let def = widgetProxy.getDefaultSize(preview.item);
                            let pct = def.w > 0 ? Math.round((w / def.w) * 100) : 100;
                            return w + "×" + h + " · " + pct + "%";
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                }

                Item { Layout.fillWidth: true }

                Repeater {
                    model: WidgetRegistry.additionalSettings(widgetProxy.wType, "top", widgetProxy.wVariant)
                    delegate: RedactorSettingLoader {
                        ownerProxy: widgetProxy
                        faceLoader: preview
                        ownerRedactor: redactorMode
                        defaultComponent: defaultAdditionalButtonComponent
                    }
                }

                // Real blur setting (not just a preview): save to config so it
                // stays off after leaving the redactor.
                ClickButton {
                    implicitHeight: s(28)
                    cornerRadius: s(9)
                    horizontalPadding: s(8)
                    buttonText: ThemeBackend.blurBackground ? "Blur: on" : "Blur: off"
                    textFontSize: s(10)
                    accentColor: ThemeBackend.blurBackground ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.blurBackground ? ThemeBackend.crust : ThemeBackend.text
                    enabled: !ThemeBackend.gameModeOverride
                    onClicked: {
                        let t = Object.assign({}, Config.getSetting("theme", {}));
                        t.blurBackground = !ThemeBackend.blurBackground;
                        Config.setSetting("theme", t);
                        ThemeBackend.syncElementOpacity();
                    }
                }

                IconButton {
                    size: s(28)
                    cornerRadius: s(9)
                    buttonIcon: "󰑖"
                    iconFontSize: s(14)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.text
                    onClicked: widgetProxy.rotateWidget()
                }

                IconButton {
                    size: s(28)
                    cornerRadius: s(9)
                    buttonIcon: "󰑐"
                    iconFontSize: s(13)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.text
                    onClicked: widgetProxy.resetWidgetSize()
                }

                DeleteButton {
                    size: s(28)
                    cornerRadius: s(9)
                    iconFontSize: s(15)
                    onClicked: redactorMode.removeWidget(widgetProxy.wId)
                }
            }

            // ── Row 2: All Variants / Shapes in a clean grid with pop-out effect ──
            GridLayout {
                visible: bottomChrome.hasVariants
                Layout.fillWidth: true
                columns: 4
                columnSpacing: s(5)
                rowSpacing: s(5)

                Repeater {
                    model: bottomChrome.variantsList
                    delegate: Rectangle {
                        id: varChip
                        required property var modelData
                        readonly property bool active: widgetProxy.wVariant === modelData.id
                        readonly property bool containsMouse: chipMa.containsMouse

                        Layout.fillWidth: true
                        implicitHeight: s(26)
                        radius: s(8)
                        color: active ? ThemeBackend.mauve : (containsMouse ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.04))
                        border.width: active ? 2 : 1
                        border.color: active ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.06)
                        scale: active ? 1.05 : (containsMouse ? 1.02 : 1.0)
                        transformOrigin: Item.Center
                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        Behavior on border.width { NumberAnimation { duration: 140 } }

                        GlassFill {
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: active ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.03)
                            tintAmount: active ? 0.45 : 0.12
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - s(8)
                            text: varChip.modelData.label || varChip.modelData.id
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(10)
                            font.bold: varChip.active
                            color: varChip.active ? ThemeBackend.crust : ThemeBackend.text
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        MouseArea {
                            id: chipMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: widgetProxy.applyVariant(varChip.modelData.id)
                        }
                    }
                }
            }

            // ── Row 3: Optional Widget-Specific Bottom Settings ──
            RowLayout {
                visible: bottomExtraRep.count > 0
                Layout.fillWidth: true
                spacing: s(6)

                Repeater {
                    id: bottomExtraRep
                    model: WidgetRegistry.additionalSettings(widgetProxy.wType, "bottom", widgetProxy.wVariant)
                    delegate: RedactorSettingLoader {
                        ownerProxy: widgetProxy
                        faceLoader: preview
                        ownerRedactor: redactorMode
                        defaultComponent: defaultAdditionalButtonComponent
                    }
                }
            }

            // ── Row 4: Compact Dual Sliders (Radius + Opacity) ──
            RowLayout {
                Layout.fillWidth: true
                spacing: s(6)

                // Border Radius
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: s(28)
                    radius: s(9)
                    color: Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: s(8)
                        anchors.rightMargin: s(8)
                        spacing: s(6)

                        Text {
                            text: "󰞁"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(12)
                            color: ThemeBackend.peach
                        }

                        Draggable {
                            id: radiusSlider
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(14)
                            Layout.alignment: Qt.AlignVCenter
                            from: 0
                            to: 48
                            stepSize: 1
                            value: ThemeBackend.borderRadius
                            backgroundColor: Qt.rgba(1, 1, 1, 0.12)
                            accentColor: ThemeBackend.peach
                            gradColor1: ThemeBackend.peach
                            gradColor2: ThemeBackend.peach
                            gradColor3: ThemeBackend.peach
                            cornerRadius: s(7)
                            handleSize: s(14)
                            handleColor: ThemeBackend.text
                            handleHoverColor: ThemeBackend.text
                            handleDragColor: ThemeBackend.text
                            handleBorderColor: ThemeBackend.crust
                            showValueBubble: false

                            onMoved: val => {
                                ThemeBackend.borderRadius = Math.round(val);
                            }
                        }

                        Text {
                            text: Math.round(ThemeBackend.borderRadius) + "px"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(9)
                            font.bold: true
                            color: ThemeBackend.subtext0
                            Layout.preferredWidth: s(24)
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }

                // Opacity
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: s(28)
                    radius: s(9)
                    color: Qt.rgba(1, 1, 1, 0.06)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: s(8)
                        anchors.rightMargin: s(8)
                        spacing: s(6)

                        Text {
                            text: "󰃟"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(12)
                            color: ThemeBackend.mauve
                        }

                        Draggable {
                            id: opacitySlider
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(14)
                            Layout.alignment: Qt.AlignVCenter
                            from: 0.0
                            to: 100.0
                            value: Math.round(widgetProxy.wOpacity * 100)
                            backgroundColor: Qt.rgba(1, 1, 1, 0.12)
                            accentColor: ThemeBackend.mauve
                            gradColor1: ThemeBackend.mauve
                            gradColor2: ThemeBackend.mauve
                            gradColor3: ThemeBackend.mauve
                            cornerRadius: s(7)
                            handleSize: s(14)
                            handleColor: ThemeBackend.text
                            handleHoverColor: ThemeBackend.text
                            handleDragColor: ThemeBackend.text
                            handleBorderColor: ThemeBackend.crust
                            showValueBubble: false

                            Connections {
                                target: widgetProxy
                                function onWOpacityChanged() {
                                    opacitySlider.value = Math.round(widgetProxy.wOpacity * 100);
                                }
                            }

                            onMoved: val => {
                                widgetProxy.model.wOpacity = val / 100.0;
                                widgetProxy.triggerSync();
                            }

                            onDragFinished: {
                                widgetProxy.finalizeSync();
                            }
                        }

                        Text {
                            text: Math.round(widgetProxy.wOpacity * 100) + "%"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(9)
                            font.bold: true
                            color: ThemeBackend.subtext0
                            Layout.preferredWidth: s(26)
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }
    }
}
