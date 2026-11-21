import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool isOpen: false
    property bool shifted: false
    property bool symbols: false

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function open() { root.isOpen = true; }
    function close() { root.isOpen = false; }
    function toggle() { root.isOpen = !root.isOpen; }

    function sendKey(k) {
        if (k.type === "char") {
            let ch = k.label;
            if (!root.symbols) {
                ch = root.shifted ? ch.toUpperCase() : ch.toLowerCase();
            }
            Quickshell.execDetached(["wtype", ch]);
            if (root.shifted) root.shifted = false;
        } else if (k.type === "special") {
            if (k.keyName === "SHIFT") {
                root.shifted = !root.shifted;
            } else if (k.keyName === "SYM") {
                root.symbols = !root.symbols;
            } else if (k.keyName === "HIDE") {
                root.close();
            } else {
                Quickshell.execDetached(["wtype", "-k", k.keyName]);
            }
        }
    }

    readonly property var alphaRows: [
        [
            { label: "1", type: "char" }, { label: "2", type: "char" }, { label: "3", type: "char" },
            { label: "4", type: "char" }, { label: "5", type: "char" }, { label: "6", type: "char" },
            { label: "7", type: "char" }, { label: "8", type: "char" }, { label: "9", type: "char" },
            { label: "0", type: "char" }, { label: "󰁮", type: "special", keyName: "BackSpace", w: 1.6 }
        ],
        [
            { label: "q", type: "char" }, { label: "w", type: "char" }, { label: "e", type: "char" },
            { label: "r", type: "char" }, { label: "t", type: "char" }, { label: "y", type: "char" },
            { label: "u", type: "char" }, { label: "i", type: "char" }, { label: "o", type: "char" },
            { label: "p", type: "char" }
        ],
        [
            { label: "a", type: "char" }, { label: "s", type: "char" }, { label: "d", type: "char" },
            { label: "f", type: "char" }, { label: "g", type: "char" }, { label: "h", type: "char" },
            { label: "j", type: "char" }, { label: "k", type: "char" }, { label: "l", type: "char" },
            { label: "󰌑", type: "special", keyName: "Return", w: 1.7, accent: true }
        ],
        [
            { label: "󰘶", type: "special", keyName: "SHIFT", w: 1.5, toggle: "shift" },
            { label: "z", type: "char" }, { label: "x", type: "char" }, { label: "c", type: "char" },
            { label: "v", type: "char" }, { label: "b", type: "char" }, { label: "n", type: "char" },
            { label: "m", type: "char" }, { label: ",", type: "char" }, { label: ".", type: "char" },
            { label: "/", type: "char" }
        ],
        [
            { label: "?123", type: "special", keyName: "SYM", w: 1.4, toggle: "sym" },
            { label: "Tab", type: "special", keyName: "Tab", w: 1.2 },
            { label: "Space", type: "special", keyName: "space", w: 5.0 },
            { label: "󰅁", type: "special", keyName: "Left", w: 1.0 },
            { label: "󰅂", type: "special", keyName: "Right", w: 1.0 },
            { label: "󰌌", type: "special", keyName: "HIDE", w: 1.2 }
        ]
    ]

    readonly property var symRows: [
        [
            { label: "!", type: "char" }, { label: "@", type: "char" }, { label: "#", type: "char" },
            { label: "$", type: "char" }, { label: "%", type: "char" }, { label: "^", type: "char" },
            { label: "&", type: "char" }, { label: "*", type: "char" }, { label: "(", type: "char" },
            { label: ")", type: "char" }, { label: "󰁮", type: "special", keyName: "BackSpace", w: 1.6 }
        ],
        [
            { label: "-", type: "char" }, { label: "_", type: "char" }, { label: "=", type: "char" },
            { label: "+", type: "char" }, { label: "[", type: "char" }, { label: "]", type: "char" },
            { label: "{", type: "char" }, { label: "}", type: "char" }, { label: "|", type: "char" },
            { label: "\\", type: "char" }
        ],
        [
            { label: ":", type: "char" }, { label: ";", type: "char" }, { label: "\"", type: "char" },
            { label: "'", type: "char" }, { label: "<", type: "char" }, { label: ">", type: "char" },
            { label: "?", type: "char" }, { label: "~", type: "char" }, { label: "`", type: "char" },
            { label: "󰌑", type: "special", keyName: "Return", w: 1.7, accent: true }
        ],
        [
            { label: "ABC", type: "special", keyName: "SYM", w: 1.6, toggle: "sym" },
            { label: "Tab", type: "special", keyName: "Tab", w: 1.2 },
            { label: "Space", type: "special", keyName: "space", w: 5.4 },
            { label: "󰅁", type: "special", keyName: "Left", w: 1.0 },
            { label: "󰅂", type: "special", keyName: "Right", w: 1.0 },
            { label: "󰌌", type: "special", keyName: "HIDE", w: 1.2 }
        ]
    ]

    IpcHandler {
        target: "osk"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    Loader {
        active: root.isOpen
        sourceComponent: PanelWindow {
            WlrLayershell.namespace: "qs-osk"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Auto
            color: "transparent"

            anchors {
                bottom: true
                left: true
                right: true
            }
            implicitHeight: root.s(270)

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.s(10)
                width: Math.min(parent.width - root.s(32), root.s(860))
                height: root.s(250)
                radius: root.s(20)
                color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.92)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.14)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: root.s(12)
                    spacing: root.s(7)

                    Repeater {
                        model: root.symbols ? root.symRows : root.alphaRows
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: root.s(6)

                            Repeater {
                                model: modelData
                                delegate: Rectangle {
                                    id: keyBtn
                                    required property var modelData
                                    property bool pressed: false
                                    readonly property bool isActiveToggle:
                                        (modelData.toggle === "shift" && root.shifted) ||
                                        (modelData.toggle === "sym" && root.symbols)

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.preferredWidth: (modelData.w || 1.0) * root.s(50)
                                    radius: root.s(10)
                                    color: pressed
                                        ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.45)
                                        : (modelData.accent || isActiveToggle)
                                            ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25)
                                            : (keyMa.containsMouse
                                                ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.90)
                                                : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75))
                                    border.width: 1
                                    border.color: isActiveToggle ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.10)

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            if (keyBtn.modelData.type === "char" && !root.symbols) {
                                                return root.shifted ? keyBtn.modelData.label.toUpperCase() : keyBtn.modelData.label;
                                            }
                                            return keyBtn.modelData.label;
                                        }
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(13)
                                        font.bold: true
                                        color: (keyBtn.modelData.accent || keyBtn.isActiveToggle) ? ThemeBackend.mauve : ThemeBackend.text
                                    }

                                    MouseArea {
                                        id: keyMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: keyBtn.pressed = true
                                        onReleased: keyBtn.pressed = false
                                        onCanceled: keyBtn.pressed = false
                                        onClicked: root.sendKey(keyBtn.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
