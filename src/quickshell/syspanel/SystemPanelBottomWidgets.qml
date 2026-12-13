import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../"
import "../reusables"

Rectangle {
    id: bottomBox
    required property var panel

    property bool expanded: false
    property int activeTab: 0 // 0: Calendar, 1: To Do, 2: Battery & Power, 3: System

    // Persistent To-Do tasks
    property var todos: []
    readonly property int pendingTaskCount: {
        let c = 0;
        for (let i = 0; i < todos.length; i++) {
            if (todos[i] && !todos[i].done) c++;
        }
        return c;
    }

    readonly property string todoFilePath: (typeof Caching !== "undefined" && Caching.getCacheDir)
        ? (Caching.getCacheDir("syspanel") + "/todos.json")
        : ((Quickshell.env("HOME") || "") + "/.cache/serpantinum/syspanel/todos.json")

    function loadTodos() {
        let raw = todoFile.text();
        if (!raw || raw.trim() === "") {
            todos = [];
            return;
        }
        try {
            let parsed = JSON.parse(raw);
            if (Array.isArray(parsed)) todos = parsed;
        } catch (e) {
            todos = [];
        }
    }

    function saveTodos() {
        let jsonStr = JSON.stringify(todos);
        saveTodoProc.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "todo-save", bottomBox.todoFilePath, jsonStr
        ];
        saveTodoProc.running = false;
        saveTodoProc.running = true;
    }

    function addTodo(title) {
        let clean = (title || "").trim();
        if (clean === "") return;
        let next = todos.slice();
        next.push({ id: Date.now(), text: clean, done: false });
        todos = next;
        saveTodos();
    }

    function toggleTodo(idx) {
        if (idx < 0 || idx >= todos.length) return;
        let next = todos.slice();
        next[idx] = Object.assign({}, next[idx], { done: !next[idx].done });
        todos = next;
        saveTodos();
    }

    function removeTodo(idx) {
        if (idx < 0 || idx >= todos.length) return;
        let next = todos.slice();
        next.splice(idx, 1);
        todos = next;
        saveTodos();
    }

    FileView {
        id: todoFile
        path: bottomBox.todoFilePath
        onLoaded: bottomBox.loadTodos()
    }

    Process {
        id: saveTodoProc
        running: false
    }

    // SysData subscription only when panel is visible & System tab is active
    property bool _sysSubscribed: false
    readonly property bool needsSysData: panel.visible && bottomBox.expanded && bottomBox.activeTab === 3
    onNeedsSysDataChanged: {
        if (needsSysData && !_sysSubscribed) {
            _sysSubscribed = true;
            SysData.subscribe();
        } else if (!needsSysData && _sysSubscribed) {
            _sysSubscribed = false;
            SysData.unsubscribe();
        }
    }
    Component.onDestruction: {
        if (_sysSubscribed) {
            _sysSubscribed = false;
            SysData.unsubscribe();
        }
    }

    // Calendar state
    property date currentDate: new Date()
    property int calYear: currentDate.getFullYear()
    property int calMonth: currentDate.getMonth() // 0..11

    readonly property var calendarCells: {
        let firstDay = new Date(calYear, calMonth, 1);
        let startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0
        let daysInMonth = new Date(calYear, calMonth + 1, 0).getDate();
        let prevMonthDays = new Date(calYear, calMonth, 0).getDate();
        let cells = [];
        for (let i = startOffset - 1; i >= 0; i--) {
            cells.push({ day: prevMonthDays - i, currentMonth: false, isToday: false });
        }
        let today = new Date();
        for (let d = 1; d <= daysInMonth; d++) {
            let isT = (d === today.getDate() && calMonth === today.getMonth() && calYear === today.getFullYear());
            cells.push({ day: d, currentMonth: true, isToday: isT });
        }
        while (cells.length < 42) {
            let nextD = cells.length - (startOffset + daysInMonth) + 1;
            cells.push({ day: nextD, currentMonth: false, isToday: false });
        }
        return cells;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: expanded ? panel.s(268) : panel.s(42)
    Layout.maximumHeight: expanded ? panel.s(268) : panel.s(42)
    clip: true
    radius: panel.boxRadius
    color: panel.isBrutal ? ThemeBackend.brutalCreamAlt : (bottomGlass.active
        ? "transparent"
        : Qt.alpha(Qt.darker(ThemeBackend.surface0, 1.08), Math.max(0.88, ThemeBackend.elementOpacity)))
    border.width: panel.isBrutal ? ThemeBackend.brutalBorderWidth : 0
    border.color: ThemeBackend.brutalInk
    layer.enabled: panel.isBrutal && visible && (panel.visible || panel.introContent > 0.001)
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: ThemeBackend.brutalInk
        shadowOpacity: 1.0
        shadowBlur: 0.0
        shadowVerticalOffset: panel.s(3)
        shadowHorizontalOffset: panel.s(3)
    }
    opacity: panel.introCore
    transform: Translate {
        x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introCore)
    }

    Behavior on Layout.preferredHeight {
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }

    GlassFill {
        id: bottomGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.35
    }

    // Collapsed Pill Bar
    Item {
        id: collapsedBar
        anchors.fill: parent
        visible: !bottomBox.expanded
        opacity: visible ? 1.0 : 0.0

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: panel.s(8)
            anchors.rightMargin: panel.s(10)
            spacing: panel.s(8)

            IconButton {
                size: panel.s(28)
                cornerRadius: panel.s(14)
                buttonIcon: "󰅃"
                iconFontSize: panel.s(16)
                accentColor: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                bgOpacity: 0.0
                textColor: panel.isBrutal ? (isHoveredOrHighlighted ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                onClicked: bottomBox.expanded = true
            }

            MouseArea {
                Layout.fillWidth: true
                Layout.fillHeight: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bottomBox.expanded = true

                RowLayout {
                    anchors.centerIn: parent
                    spacing: panel.s(6)

                    Text {
                        text: Qt.formatDate(bottomBox.currentDate, "dd MMMM yyyy")
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: panel.s(12)
                        color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    }

                    Text {
                        text: "•"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(12)
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay1
                    }

                    Text {
                        text: bottomBox.pendingTaskCount + (bottomBox.pendingTaskCount === 1 ? " task" : " tasks")
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: panel.s(12)
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext1
                    }
                }
            }

            // Compact battery badge on right (clickable to jump to Battery & Power tab)
            Rectangle {
                visible: !panel.isDesktop
                Layout.preferredHeight: panel.s(26)
                Layout.preferredWidth: batPillRow.implicitWidth + panel.s(14)
                radius: height / 2
                color: panel.isBrutal ? (batPillMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (batPillMa.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface1)
                border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 0
                border.color: ThemeBackend.brutalInk

                RowLayout {
                    id: batPillRow
                    anchors.centerIn: parent
                    spacing: panel.s(4)

                    Text {
                        text: panel.isCharging ? "󰂄" : (panel.batCapacity > 20 ? "󰁹" : "󰂃")
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: panel.s(12)
                        color: panel.batColorFlat
                    }

                    Text {
                        text: panel.batCapacity + "%"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(10)
                        color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    }
                }

                MouseArea {
                    id: batPillMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        bottomBox.activeTab = 2;
                        bottomBox.expanded = true;
                    }
                }
            }
        }
    }

    // Expanded Tabbed Widget Area
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.s(10)
        spacing: panel.s(8)
        visible: bottomBox.expanded

        // Tab Bar Header
        RowLayout {
            Layout.fillWidth: true
            spacing: panel.s(6)

            IconButton {
                size: panel.s(28)
                cornerRadius: panel.s(14)
                buttonIcon: "󰅀"
                iconFontSize: panel.s(16)
                accentColor: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                bgOpacity: 0.0
                textColor: panel.isBrutal ? (isHoveredOrHighlighted ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                onClicked: bottomBox.expanded = false
            }

            Repeater {
                model: [
                    { idx: 0, icon: "󰃭", label: "Calendar" },
                    { idx: 1, icon: "󰄲", label: "To Do" },
                    { idx: 2, icon: "󰂀", label: "Power" },
                    { idx: 3, icon: "󰍛", label: "System" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSel: bottomBox.activeTab === modelData.idx
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(28)
                    radius: height / 2
                    color: panel.isBrutal ? (isSel ? ThemeBackend.brutalPurple : (tabMa.containsMouse ? "#ffffff" : "transparent")) : (isSel ? ThemeBackend.blue : (tabMa.containsMouse ? ThemeBackend.surface1 : "transparent"))
                    border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: panel.s(5)

                        Text {
                            text: modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: panel.s(13)
                            color: panel.isBrutal ? (isSel ? "#ffffff" : ThemeBackend.brutalInkSub) : (isSel ? ThemeBackend.crust : ThemeBackend.subtext0)
                        }

                        Text {
                            text: modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(10)
                            color: panel.isBrutal ? (isSel ? "#ffffff" : ThemeBackend.brutalInk) : (isSel ? ThemeBackend.crust : ThemeBackend.text)
                        }
                    }

                    MouseArea {
                        id: tabMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bottomBox.activeTab = modelData.idx
                    }
                }
            }
        }

        // Active Tab Stack
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: bottomBox.activeTab

            // Tab 0: Calendar
            ColumnLayout {
                spacing: panel.s(6)

                RowLayout {
                    Layout.fillWidth: true

                    IconButton {
                        size: panel.s(26)
                        cornerRadius: panel.s(8)
                        buttonIcon: "󰅁"
                        iconFontSize: panel.s(14)
                        accentColor: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        textColor: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        onClicked: {
                            if (bottomBox.calMonth === 0) { bottomBox.calMonth = 11; bottomBox.calYear--; }
                            else bottomBox.calMonth--;
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: Qt.formatDate(new Date(bottomBox.calYear, bottomBox.calMonth, 1), "MMMM yyyy")
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(12)
                        color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    }

                    IconButton {
                        size: panel.s(26)
                        cornerRadius: panel.s(8)
                        buttonIcon: "󰅂"
                        iconFontSize: panel.s(14)
                        accentColor: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        textColor: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        onClicked: {
                            if (bottomBox.calMonth === 11) { bottomBox.calMonth = 0; bottomBox.calYear++; }
                            else bottomBox.calMonth++;
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 7
                    columnSpacing: panel.s(4)
                    rowSpacing: panel.s(2)

                    Repeater {
                        model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                        delegate: Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(9)
                            color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                        }
                    }

                    Repeater {
                        model: bottomBox.calendarCells
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: panel.s(22)
                            radius: panel.s(6)
                            color: modelData.isToday ? (panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue) : "transparent"
                            border.width: panel.isBrutal && modelData.isToday ? Math.max(1.5, panel.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk

                            Text {
                                anchors.centerIn: parent
                                text: modelData.day
                                font.family: ThemeBackend.fontFamily
                                font.weight: modelData.isToday ? Font.Black : Font.Medium
                                font.pixelSize: panel.s(10)
                                color: modelData.isToday ? ThemeBackend.crust
                                    : (panel.isBrutal ? (modelData.currentMonth ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (modelData.currentMonth ? ThemeBackend.text : ThemeBackend.overlay0))
                            }
                        }
                    }
                }
            }

            // Tab 1: To Do
            ColumnLayout {
                spacing: panel.s(6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: panel.s(6)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: panel.s(30)
                        radius: panel.s(8)
                        color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : (todoInput.activeFocus ? 1 : 0)
                        border.color: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue

                        TextInput {
                            id: todoInput
                            anchors.fill: parent
                            anchors.leftMargin: panel.s(10)
                            anchors.rightMargin: panel.s(10)
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: panel.s(11)
                            color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            clip: true
                            onAccepted: {
                                bottomBox.addTodo(text);
                                text = "";
                            }

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Add a task and press Enter..."
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: panel.s(11)
                                color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                                visible: !todoInput.text && !todoInput.activeFocus
                            }
                        }
                    }

                    IconButton {
                        size: panel.s(30)
                        cornerRadius: panel.s(8)
                        buttonIcon: "󰐕"
                        iconFontSize: panel.s(15)
                        accentColor: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue
                        textColor: ThemeBackend.crust
                        onClicked: {
                            bottomBox.addTodo(todoInput.text);
                            todoInput.text = "";
                        }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: panel.s(4)
                    model: bottomBox.todos
                    boundsBehavior: Flickable.StopAtBounds

                    Text {
                        anchors.centerIn: parent
                        visible: bottomBox.todos.length === 0
                        text: "No tasks yet"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(11)
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                    }

                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: panel.s(30)
                        radius: panel.s(8)
                        color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: panel.s(8)
                            anchors.rightMargin: panel.s(6)
                            spacing: panel.s(8)

                            Text {
                                text: modelData.done ? "󰱒" : "󰄱"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: panel.s(15)
                                color: modelData.done ? (panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue) : (panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0)

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bottomBox.toggleTodo(index)
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: modelData.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: panel.s(11)
                                font.strikeout: modelData.done
                                color: modelData.done ? (panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0) : (panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text)
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bottomBox.toggleTodo(index)
                                }
                            }

                            IconButton {
                                size: panel.s(22)
                                cornerRadius: panel.s(6)
                                buttonIcon: "󰅖"
                                iconFontSize: panel.s(12)
                                accentColor: "transparent"
                                textColor: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay1
                                onClicked: bottomBox.removeTodo(index)
                            }
                        }
                    }
                }
            }

            // Tab 2: Battery, Power Profiles & Session Power Actions
            ColumnLayout {
                spacing: panel.s(8)

                // Battery FluidWave + Power Profile Switch
                Rectangle {
                    id: batCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: panel.s(66)
                    radius: panel.cardRadius
                    color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    clip: true

                    property real fillLevel: panel.animCapacity / 100
                    property real maxWaveAmp: panel.isCharging ? panel.s(8) : panel.s(5)
                    property real waveAmp: (fillLevel < 0.99 && fillLevel > 0.01) ? maxWaveAmp * Math.sin(fillLevel * Math.PI) : 0

                    FluidWave {
                        id: batWave
                        anchors.fill: parent
                        visible: (panel.visible || panel.introContent > 0.001) && bottomBox.expanded && bottomBox.activeTab === 2 && !panel.isDesktop && batCard.fillLevel > 0.001
                        property real wavePhase: 0.0
                        NumberAnimation on wavePhase {
                            running: batWave.visible && batCard.fillLevel > 0.0 && batCard.fillLevel < 1.0
                            loops: Animation.Infinite
                            from: 0; to: Math.PI * 2; duration: panel.isCharging ? 1200 : 2200
                        }
                        radius: batCard.radius
                        fillLevel: batCard.fillLevel
                        waveAmp: (batCard.fillLevel < 0.99 && batCard.waveAmp > 0) ? Math.min(batCard.waveAmp, Math.min(width * batCard.fillLevel, width * (1.0 - batCard.fillLevel))) : 0
                        phase: wavePhase
                        vertical: 0.0
                        color1: panel.batColorFlat
                        color2: panel.batColorFlat
                    }

                    component BatteryInfoRow: RowLayout {
                        property color labelColor: ThemeBackend.text
                        property color subColor: ThemeBackend.subtext0
                        anchors.leftMargin: panel.s(14)
                        anchors.rightMargin: panel.s(14)
                        spacing: panel.s(10)

                        Text {
                            text: panel.isCharging ? "󰂄" : (panel.batCapacity > 20 ? "󰁹" : "󰂃")
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: panel.s(24)
                            color: labelColor
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0

                            Text {
                                text: panel.isDesktop ? "AC Power" : (panel.batCapacity + "%")
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: panel.s(16)
                                color: labelColor
                            }

                            Text {
                                text: panel.isDesktop ? "Desktop" : panel.batStatus
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: panel.s(9)
                                color: subColor
                            }
                        }
                    }

                    // Base unfilled contrast layer
                    BatteryInfoRow {
                        anchors.fill: parent
                        labelColor: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        subColor: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                    }

                    // Clipped dark-text layer over filled wave
                    Item {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        visible: !panel.isDesktop && batCard.fillLevel > 0.001
                        width: Math.max(0, Math.min(parent.width, parent.width * batCard.fillLevel))
                        clip: true

                        BatteryInfoRow {
                            width: batCard.width
                            height: batCard.height
                            labelColor: ThemeBackend.crust
                            subColor: Qt.alpha(ThemeBackend.crust, 0.85)
                        }
                    }

                    Item {
                        id: profileSwitchWrap
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: panel.s(10)
                        width: profileSwitch.implicitWidth
                        height: profileSwitch.implicitHeight

                        Rectangle {
                            visible: !profileSwitch.glassActive
                            anchors.fill: parent
                            anchors.topMargin: panel.s(1.5)
                            anchors.bottomMargin: -panel.s(1.5)
                            radius: profileSwitch.cornerRadius
                            color: Qt.rgba(0, 0, 0, 0.28)
                        }

                        Switch {
                            id: profileSwitch
                            anchors.fill: parent
                            implicitWidth: PowerProfiles.hasPerformanceProfile ? panel.s(186) : panel.s(126)
                            implicitHeight: panel.s(44)
                            cornerRadius: panel.s(12)
                            fontPixelSize: panel.s(17)
                            options: PowerProfiles.hasPerformanceProfile ? ["󰌪", "󰗑", "󰓅"] : ["󰌪", "󰗑"]
                            accentColor: panel.profileColor
                            baseColor: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                            textColor: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            activeTextColor: ThemeBackend.crust
                            currentIndex: {
                                if (PowerProfiles.hasPerformanceProfile) {
                                    if (panel.powerProfile === "power-saver") return 0;
                                    if (panel.powerProfile === "balanced") return 1;
                                    return 2;
                                }
                                return panel.powerProfile === "power-saver" ? 0 : 1;
                            }
                            onValueChanged: (idx) => {
                                if (PowerProfiles.hasPerformanceProfile) {
                                    if (idx === 0) PowerProfiles.profile = PowerProfile.PowerSaver;
                                    else if (idx === 1) PowerProfiles.profile = PowerProfile.Balanced;
                                    else PowerProfiles.profile = PowerProfile.Performance;
                                } else {
                                    PowerProfiles.profile = (idx === 0) ? PowerProfile.PowerSaver : PowerProfile.Balanced;
                                }
                            }
                        }
                    }
                }

                // Slide-out Session & Power drawer filling down to the bottom edge
                SystemPanelPowerActions {
                    id: powerActionsRow
                    panel: bottomBox.panel
                    container: bottomBox
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }
            }

            // Tab 3: System Monitor
            GridLayout {
                columns: 2
                columnSpacing: panel.s(8)
                rowSpacing: panel.s(8)

                component StatBox: Rectangle {
                    property string statIcon: ""
                    property string statLabel: ""
                    property string statValue: ""
                    property color statColor: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: panel.cardRadius
                    color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: panel.s(10)
                        spacing: panel.s(10)

                        Text {
                            text: statIcon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: panel.s(22)
                            color: statColor
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: panel.s(1)

                            Text {
                                text: statLabel
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: panel.s(10)
                                color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                            }

                            Text {
                                text: statValue
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: panel.s(14)
                                color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            }
                        }
                    }
                }

                StatBox {
                    statIcon: "󰍛"
                    statLabel: "CPU Usage"
                    statValue: SysData.cpu + "%"
                    statColor: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue
                }
                StatBox {
                    statIcon: "󰘚"
                    statLabel: "Memory"
                    statValue: SysData.ramPercent + "% (" + SysData.ramGb.toFixed(1) + " GB)"
                    statColor: panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.mauve
                }
                StatBox {
                    statIcon: "󰔏"
                    statLabel: "CPU Temp"
                    statValue: SysData.temp + "°C"
                    statColor: SysData.temp > 80 ? ThemeBackend.red : ThemeBackend.peach
                }
                StatBox {
                    statIcon: "󰋊"
                    statLabel: "Root Disk"
                    statValue: SysData.diskPercent + "% (" + Math.round(SysData.diskGb) + "/" + Math.round(SysData.diskTotalGb) + " GB)"
                    statColor: ThemeBackend.green
                }
            }
        }
    }
}
