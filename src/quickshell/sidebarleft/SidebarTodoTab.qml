import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

ColumnLayout {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }
    spacing: s(8)

    property var todos: []

    function loadTodos() {
        let cfg = (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
        todos = Array.isArray(cfg.todos) ? cfg.todos.slice() : [];
    }

    function saveTodos(list) {
        todos = list;
        let cfg = Object.assign({}, Config.getSetting("sidebar", {}));
        cfg.todos = list;
        Config.setSetting("sidebar", cfg);
    }

    function addTodo() {
        let txt = todoIn.text.trim();
        if (txt === "") return;
        todoIn.text = "";
        let next = todos.slice();
        next.unshift({ text: txt, done: false });
        saveTodos(next);
    }

    function toggleTodo(idx) {
        let next = todos.slice();
        next[idx] = { text: next[idx].text, done: !next[idx].done };
        saveTodos(next);
    }

    function removeTodo(idx) {
        let next = todos.slice();
        next.splice(idx, 1);
        saveTodos(next);
    }

    Component.onCompleted: loadTodos()

    // Add bar
    RowLayout {
        Layout.fillWidth: true
        spacing: root.s(6)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(36)
            radius: root.s(10)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
            border.width: 1
            border.color: todoIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

            TextInput {
                id: todoIn
                anchors.fill: parent
                anchors.leftMargin: root.s(10)
                anchors.rightMargin: root.s(10)
                verticalAlignment: TextInput.AlignVCenter
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                clip: true
                onAccepted: root.addTodo()

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: parent.text === ""
                    text: "Add a task..."
                    color: ThemeBackend.overlay0
                    font: parent.font
                }
            }
        }

        Rectangle {
            width: root.s(36); height: root.s(36); radius: root.s(10)
            color: ThemeBackend.mauve
            Text { anchors.centerIn: parent; text: "+"; font.pixelSize: root.s(18); font.weight: Font.Bold; color: ThemeBackend.crust }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addTodo() }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.s(6)
        model: root.todos

        Text {
            anchors.centerIn: parent
            visible: root.todos.length === 0
            text: "No tasks yet"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0
        }

        delegate: Rectangle {
            required property int index
            required property var modelData
            width: ListView.view.width
            implicitHeight: tdRow.implicitHeight + root.s(16)
            radius: root.s(10)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)

            RowLayout {
                id: tdRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(8)
                spacing: root.s(8)

                Text {
                    text: modelData.done ? "󰄲" : "󰄱"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(16)
                    color: modelData.done ? ThemeBackend.green : ThemeBackend.subtext0
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTodo(index) }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.strikeout: modelData.done
                    color: modelData.done ? ThemeBackend.overlay1 : ThemeBackend.text
                    wrapMode: Text.Wrap
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTodo(index) }
                }

                Text {
                    text: "󰅖"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: ThemeBackend.red
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.removeTodo(index) }
                }
            }
        }
    }
}
