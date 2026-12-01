import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../"
import "../reusables"

Item {
    id: root
    required property var pickerRoot
    required property var wallModel
    property int currentIndex: 0
    property string mediaTab: "all" // "all", "static", "animated"
    property string localQuery: ""

    function s(val) { return pickerRoot ? pickerRoot.s(val) : val; }

    property var filteredItems: []

    function rebuildFiltered() {
        let out = [];
        if (!wallModel) {
            filteredItems = out;
            return;
        }
        let q = (localQuery || "").trim().toLowerCase();
        for (let i = 0; i < wallModel.count; i++) {
            let item = wallModel.get(i);
            let fn = String(item.fileName || "");
            if (q !== "" && fn.toLowerCase().indexOf(q) === -1) continue;
            let isVid = (item.isVideo !== undefined && item.isVideo !== null)
                ? !!item.isVideo
                : (fn.toLowerCase().match(/\.(mp4|mkv|mov|webm|gif)$/) !== null || fn.startsWith("000_"));
            if (mediaTab === "static" && isVid) continue;
            if (mediaTab === "animated" && !isVid) continue;
            out.push({
                fileName: fn,
                fileUrl: String(item.fileUrl || ""),
                posterUrl: String(item.posterUrl || ""),
                isVideo: isVid
            });
        }
        filteredItems = out;
        if (currentIndex >= out.length) currentIndex = Math.max(0, out.length - 1);
    }

    onMediaTabChanged: rebuildFiltered()
    onLocalQueryChanged: rebuildFiltered()
    Component.onCompleted: rebuildFiltered()

    Connections {
        target: root.wallModel
        function onCountChanged() { root.rebuildFiltered(); }
    }

    function step(delta) {
        if (filteredItems.length === 0) return;
        currentIndex = Math.max(0, Math.min(filteredItems.length - 1, currentIndex + delta));
        carouselList.currentIndex = currentIndex;
        carouselList.positionViewAtIndex(currentIndex, ListView.Center);
    }

    function applyCurrent() {
        if (currentIndex < 0 || currentIndex >= filteredItems.length || !pickerRoot || pickerRoot.isApplying) return;
        let item = filteredItems[currentIndex];
        pickerRoot.applyWallpaper(item.fileName, item.isVideo);
    }

    function focusSearch() {
        carouselSearch.forceActiveFocus();
    }

    // Click outside to close
    MouseArea {
        anchors.fill: parent
        onClicked: if (pickerRoot) pickerRoot.closePicker()
        onWheel: (wheel) => {
            let delta = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y) ? wheel.angleDelta.x : wheel.angleDelta.y;
            if (delta !== 0) root.step(delta > 0 ? 1 : -1);
            wheel.accepted = true;
        }
    }

    // Compact Bottom Floating Glass Dock
    Rectangle {
        id: dockPanel
        width: Math.min(parent.width - root.s(64), root.s(1120))
        height: root.s(288)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: pickerRoot ? pickerRoot.pickerUiOffsetY : 0
        radius: Math.max(root.s(22), ThemeBackend.borderRadius)
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.base, Math.max(0.84, ThemeBackend.elementOpacity))
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.14)
        clip: true

        transform: Translate {
            y: pickerRoot && pickerRoot.isReady ? 0 : root.s(36)
            Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        }
        opacity: pickerRoot && pickerRoot.isReady ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(18)
            spacing: root.s(14)

            // Top Segmented Tabs: All | Static | Animated
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: root.s(8)

                Rectangle {
                    height: root.s(34)
                    width: tabRow.implicitWidth + root.s(8)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.surface0, 0.9)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.text, 0.08)

                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: root.s(4)

                        Repeater {
                            model: [
                                { id: "all", label: "All", icon: "󰕰" },
                                { id: "static", label: "Static", icon: "󰋩" },
                                { id: "animated", label: "Animated", icon: "󰐊" }
                            ]
                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool active: root.mediaTab === modelData.id
                                height: root.s(26)
                                width: tabBtnRow.implicitWidth + root.s(20)
                                radius: height / 2
                                color: active ? ThemeBackend.mauve : (tabMouse.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.9) : "transparent")
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    id: tabBtnRow
                                    anchors.centerIn: parent
                                    spacing: root.s(6)
                                    Text {
                                        text: tabBtn.modelData.icon
                                        color: tabBtn.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(13)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: tabBtn.modelData.label
                                        color: tabBtn.active ? ThemeBackend.crust : ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        font.bold: tabBtn.active
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mediaTab = tabBtn.modelData.id
                                }
                            }
                        }
                    }
                }
            }

            // Horizontal 5-Card Carousel
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: carouselList
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    spacing: root.s(14)
                    clip: true
                    model: root.filteredItems
                    currentIndex: root.currentIndex
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: width * 0.30
                    preferredHighlightEnd: width * 0.70
                    highlightMoveDuration: 180
                    cacheBuffer: root.s(600)

                    delegate: Item {
                        id: cItem
                        required property var modelData
                        required property int index
                        readonly property bool isSelected: index === root.currentIndex
                        readonly property string imgSrc: modelData.isVideo ? modelData.posterUrl : modelData.fileUrl

                        width: isSelected ? root.s(226) : root.s(196)
                        height: carouselList.height
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                        Rectangle {
                            id: cCard
                            anchors.fill: parent
                            anchors.topMargin: cItem.isSelected ? 0 : root.s(8)
                            anchors.bottomMargin: cItem.isSelected ? 0 : root.s(8)
                            Behavior on anchors.topMargin { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on anchors.bottomMargin { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                            radius: root.s(14)
                            color: cItem.isSelected ? Qt.alpha(ThemeBackend.mauve, 0.25) : Qt.alpha(ThemeBackend.surface0, 0.6)
                            border.width: cItem.isSelected ? root.s(2.5) : 1
                            border.color: cItem.isSelected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.12)
                            opacity: cItem.isSelected ? 1.0 : (cMouse.containsMouse ? 0.92 : 0.78)
                            Behavior on opacity { NumberAnimation { duration: 180 } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: root.s(5)
                                spacing: root.s(4)

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        id: cMask
                                        anchors.fill: parent
                                        radius: root.s(10)
                                        visible: false
                                        layer.enabled: true
                                    }

                                    Item {
                                        anchors.fill: parent
                                        layer.enabled: true
                                        layer.effect: MultiEffect {
                                            maskEnabled: true
                                            maskSource: cMask
                                        }
                                        Image {
                                            anchors.fill: parent
                                            source: cItem.imgSrc
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: false
                                            sourceSize.width: 360
                                            sourceSize.height: 220
                                        }
                                    }

                                    Rectangle {
                                        visible: cItem.modelData.isVideo
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.margins: root.s(6)
                                        width: root.s(22)
                                        height: root.s(22)
                                        radius: width / 2
                                        color: Qt.alpha(ThemeBackend.base, 0.78)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰐊"
                                            color: ThemeBackend.mauve
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(11)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: pickerRoot ? pickerRoot.getCleanName(cItem.modelData.fileName) : cItem.modelData.fileName
                                    color: cItem.isSelected ? ThemeBackend.text : ThemeBackend.subtext1
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    font.bold: cItem.isSelected
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: cMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentIndex = cItem.index
                                onDoubleClicked: root.currentIndex = cItem.index
                            }
                        }
                    }
                }

                // Empty state
                Text {
                    visible: root.filteredItems.length === 0
                    anchors.centerIn: parent
                    text: "No wallpapers found"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                }
            }

            // Bottom Control Row: <  [ Search wallpapers... ]  >  ✓  ✕
            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(8)

                // Previous
                Rectangle {
                    width: root.s(36)
                    height: root.s(36)
                    radius: width / 2
                    color: prevMouse.containsMouse ? Qt.alpha(ThemeBackend.surface2, 0.9) : Qt.alpha(ThemeBackend.surface0, 0.9)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅁"
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(16)
                    }
                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.step(-1)
                    }
                }

                // Search bar
                Rectangle {
                    Layout.fillWidth: true
                    height: root.s(36)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.surface0, 0.92)
                    border.width: carouselSearch.activeFocus ? 1.5 : 1
                    border.color: carouselSearch.activeFocus ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.12)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(14)
                        anchors.rightMargin: root.s(14)
                        spacing: root.s(8)

                        Text {
                            text: "󰍉"
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(14)
                        }

                        TextInput {
                            id: carouselSearch
                            Layout.fillWidth: true
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            clip: true
                            onTextChanged: root.localQuery = text

                            Text {
                                visible: carouselSearch.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Search wallpapers"
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                            }

                            Keys.onPressed: (event) => {
                                if (event.key === Qt.Key_Left) {
                                    root.step(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Right) {
                                    root.step(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    root.applyCurrent();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Escape) {
                                    if (carouselSearch.text.length > 0) carouselSearch.text = "";
                                    else if (pickerRoot) pickerRoot.closePicker();
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                // Next
                Rectangle {
                    width: root.s(36)
                    height: root.s(36)
                    radius: width / 2
                    color: nextMouse.containsMouse ? Qt.alpha(ThemeBackend.surface2, 0.9) : Qt.alpha(ThemeBackend.surface0, 0.9)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅂"
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(16)
                    }
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.step(1)
                    }
                }

                // Apply
                Rectangle {
                    width: root.s(36)
                    height: root.s(36)
                    radius: width / 2
                    color: applyDockMouse.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.85)
                    Text {
                        anchors.centerIn: parent
                        text: "󰄬"
                        color: ThemeBackend.crust
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(16)
                        font.bold: true
                    }
                    MouseArea {
                        id: applyDockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyCurrent()
                    }
                }

                // Close
                Rectangle {
                    width: root.s(36)
                    height: root.s(36)
                    radius: width / 2
                    color: closeDockMouse.containsMouse ? Qt.alpha(ThemeBackend.red, 0.3) : Qt.alpha(ThemeBackend.surface0, 0.9)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(15)
                    }
                    MouseArea {
                        id: closeDockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (pickerRoot) pickerRoot.closePicker()
                    }
                }
            }
        }
    }
}
