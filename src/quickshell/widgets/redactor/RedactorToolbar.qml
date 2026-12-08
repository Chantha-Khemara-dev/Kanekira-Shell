import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import ".."
import "../../reusables"

WidgetPicker {
    id: toolbar

    required property var host
    required property var redactorWindow

    anchors.bottom: parent.bottom
    anchors.bottomMargin: s(12)
    anchors.horizontalCenter: parent.horizontalCenter
    z: 200000
    maxWidth: redactor ? Math.round(redactor.width * redactor.stageScale) : s(1200)

    // Hide the picker whenever it would cover a widget — even when the panel
    // is expanded. Clicking empty space clears the selection and brings it back.
    opacity: (redactor && redactor.stageScale < 0.92) ? 1.0 : 0.0
    visible: opacity > 0
    enabled: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
    transform: Translate {
        y: (redactor && redactor.stageScale < 0.92) ? 0 : s(28)
        Behavior on y { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
    }

    // ── Left Undo / Redo (placed in leadingComponent before category tabs) ──
    leadingComponent: Component {
        Rectangle {
            implicitWidth: undoRedoRow.implicitWidth + s(6)
            implicitHeight: toolbar.controlHeight
            radius: toolbar.controlHeight / 2
            color: Qt.rgba(1, 1, 1, 0.04)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)

            RowLayout {
                id: undoRedoRow
                anchors.fill: parent
                anchors.margins: s(2)
                spacing: s(2)

                IconButton {
                    size: toolbar.controlHeight - s(4)
                    cornerRadius: s(9)
                    buttonIcon: "󰕌"
                    iconFontSize: s(15)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    bgOpacity: (redactor && redactor.canUndo && isHoveredOrHighlighted) ? 1.0 : 0.0
                    textColor: (redactor && redactor.canUndo) ? ThemeBackend.text : ThemeBackend.subtext0
                    opacity: (redactor && redactor.canUndo) ? 1.0 : 0.35
                    enabled: redactor ? redactor.canUndo : false
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: {
                        if (redactor) redactor.undo();
                    }
                }

                IconButton {
                    size: toolbar.controlHeight - s(4)
                    cornerRadius: s(9)
                    buttonIcon: "󰑎"
                    iconFontSize: s(15)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    bgOpacity: (redactor && redactor.canRedo && isHoveredOrHighlighted) ? 1.0 : 0.0
                    textColor: (redactor && redactor.canRedo) ? ThemeBackend.text : ThemeBackend.subtext0
                    opacity: (redactor && redactor.canRedo) ? 1.0 : 0.35
                    enabled: redactor ? redactor.canRedo : false
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: {
                        if (redactor) redactor.redo();
                    }
                }
            }
        }
    }

    // ── Right Controls: Capsule Search, Grid, Clear, Done ──
    Input {
        id: searchField
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: s(210)
        implicitHeight: toolbar.controlHeight
        cornerRadius: s(17)
        placeholderText: I18n.t("widgets.redactor.search", "Search widgets")
        leadingIcon: "󰍉"
        showClearButton: true
        fontPixelSize: s(12)
        baseColor: Qt.rgba(1, 1, 1, 0.06)
        borderColor: Qt.rgba(1, 1, 1, 0.08)
        textColor: ThemeBackend.text
        subTextColor: ThemeBackend.subtext0
        accentColor: ThemeBackend.blue
        text: toolbar.searchQuery
        onTextEdited: (newText) => {
            toolbar.searchQuery = newText;
            if (newText.length > 0 && toolbar.currentIndex < 0) {
                toolbar.currentIndex = 0;
            }
        }
        onCleared: {
            toolbar.searchQuery = "";
        }
    }

    IconButton {
        size: toolbar.controlHeight
        cornerRadius: toolbar.controlHeight / 2
        buttonIcon: "󰕰"
        iconFontSize: s(16)
        accentColor: redactor.gridEnabled ? ThemeBackend.blue : (isHoveredOrHighlighted ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05))
        bgOpacity: 1.0
        textColor: redactor.gridEnabled ? ThemeBackend.crust : ThemeBackend.text
        Layout.alignment: Qt.AlignVCenter

        onClicked: {
            let turningOn = !redactor.gridEnabled;
            redactor.gridEnabled = turningOn;
            if (turningOn) {
                redactor.snapAllWidgetsToGrid();
            }
        }
    }

    IconButton {
        size: toolbar.controlHeight
        cornerRadius: toolbar.controlHeight / 2
        buttonIcon: "󰑐"
        iconFontSize: s(16)
        accentColor: isHoveredOrHighlighted ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
        bgOpacity: 1.0
        textColor: ThemeBackend.text
        Layout.alignment: Qt.AlignVCenter
        visible: redactor.activeWidgetsModel ? (redactor.activeWidgetsModel.count > 0) : false
        onClicked: redactor.removeAllWidgets()
    }

    ClickButton {
        Layout.alignment: Qt.AlignVCenter
        maxWidth: s(108)
        implicitHeight: toolbar.controlHeight
        horizontalPadding: s(16)
        cornerRadius: s(17)
        buttonIcon: "󰄬"
        iconFontSize: s(14)
        buttonText: I18n.t("widgets.redactor.done", "Done")
        textFontSize: s(12)
        accentColor: ThemeBackend.blue
        textColor: ThemeBackend.crust
        onClicked: {
            redactor.selectedId = "";
            host.targetSelectedWidgetId = "";
            redactorWindow.exitRedactor();
        }
    }
}
