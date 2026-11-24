pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../"

StyledOverlayWidget {
    id: root

    readonly property bool silent: Boolean(Config.getSetting("notifications.dnd", false))
    property int totalCount: 0
    property int unreadCount: 0
    property bool undoShown: false
    property var clearedBackup: []

    function syncCounts(): void {
        const m = NotificationManager.globalNotificationHistory;
        if (!m) {
            root.totalCount = 0;
            root.unreadCount = 0;
            return;
        }
        let unread = 0;
        for (let i = 0; i < m.count; i++) {
            const item = m.get(i);
            if (item && !item.read) unread++;
        }
        root.totalCount = m.count;
        root.unreadCount = unread;
    }

    Connections {
        target: NotificationManager.globalNotificationHistory
        function onCountChanged(): void { root.syncCounts(); }
        function onDataChanged(): void { root.syncCounts(); }
    }
    Component.onCompleted: root.syncCounts()

    fact: root.totalCount === 0 ? (root.silent ? "Silent" : "")
        : root.silent ? `Silent · ${root.totalCount} total`
        : `${root.unreadCount} unread · ${root.totalCount} total`

    property var _later: null
    function later(fn: var): void {
        root._later = fn;
        laterTimer.restart();
    }
    Timer {
        id: laterTimer
        interval: 0
        onTriggered: {
            const fn = root._later;
            root._later = null;
            if (fn) fn();
        }
    }

    Timer {
        id: undoTimer
        interval: 6000
        onTriggered: {
            root.undoShown = false;
            root.clearedBackup = [];
        }
    }

    function toggleDnd(): void {
        const cfg = Object.assign({}, Config.getSetting("notifications", { "dnd": false }));
        cfg.dnd = !Boolean(cfg.dnd);
        Config.setSetting("notifications", cfg);
    }

    function markAllRead(): void {
        const m = NotificationManager.globalNotificationHistory;
        for (let i = 0; i < m.count; i++) {
            const item = m.get(i);
            if (item && !item.read) NotificationManager.markAsRead(item.uid);
        }
        root.syncCounts();
    }

    function clearAllWithUndo(): void {
        const m = NotificationManager.globalNotificationHistory;
        const snap = [];
        for (let i = 0; i < m.count; i++) {
            const d = m.get(i);
            if (!d) continue;
            snap.push({
                appName: d.appName,
                summary: d.summary,
                body: d.body,
                iconPath: d.iconPath,
                image: d.image,
                imagePath: d.imagePath,
                actionsJson: d.actionsJson,
                hasActions: d.hasActions,
                uid: d.uid,
                notif: d.notif,
                timestamp: d.timestamp,
                urgency: d.urgency,
                read: d.read
            });
        }
        root.clearedBackup = snap;
        NotificationManager.clearNotifications();
        root.undoShown = true;
        undoTimer.restart();
    }

    function restoreCleared(): void {
        const m = NotificationManager.globalNotificationHistory;
        for (let i = 0; i < root.clearedBackup.length; i++) {
            m.append(root.clearedBackup[i]);
        }
        root.clearedBackup = [];
        root.undoShown = false;
        undoTimer.stop();
        root.syncCounts();
    }

    function friendlyTime(ts: real): string {
        if (!ts || ts <= 0) return "";
        const diffSec = Math.max(0, Math.floor((Date.now() - ts) / 1000));
        if (diffSec < 60) return "now";
        if (diffSec < 3600) return Math.floor(diffSec / 60) + "m";
        if (diffSec < 86400) return Math.floor(diffSec / 3600) + "h";
        return Math.floor(diffSec / 86400) + "d";
    }

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(320 * root.d)
        implicitHeight: Math.round(300 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(8 * root.d)

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: Math.round(2 * root.d)
                boundsBehavior: Flickable.StopAtBounds
                model: NotificationManager.globalNotificationHistory
                delegate: NotificationRow {
                    width: ListView.view.width
                }

                Column {
                    anchors.centerIn: parent
                    visible: root.totalCount === 0
                    spacing: Math.round(6 * root.d)
                    MaterialIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.silent ? "notifications_paused" : "notifications_active"
                        iconSize: Math.round(28 * root.d)
                        color: OverlayLook.colFaint
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "All caught up"
                        color: OverlayLook.colFaint
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(2 * root.d)
                OverlayButton {
                    glyph: "notifications_paused"
                    toggled: root.silent
                    tip: "Do not disturb"
                    onClicked: root.toggleDnd()
                }
                OverlayButton {
                    glyph: "done_all"
                    enabled: root.unreadCount > 0
                    tip: "Mark all as read"
                    onClicked: root.markAllRead()
                }
                OverlayButton {
                    glyph: "right_panel_open"
                    tip: "Open notification center"
                    onClicked: {
                        OverlayController.hide();
                        Quickshell.execDetached(["serpantinum", "msg", "toggle", "notifications"]);
                    }
                }
                Item { Layout.fillWidth: true }
                OverlayButton {
                    visible: root.undoShown && root.clearedBackup.length > 0
                    glyph: "undo"
                    label: "Undo"
                    toggled: true
                    onClicked: root.restoreCleared()
                }
                OverlayButton {
                    visible: !(root.undoShown && root.clearedBackup.length > 0)
                    enabled: root.totalCount > 0
                    glyph: "delete_sweep"
                    label: "Clear all"
                    onClicked: root.clearAllWithUndo()
                }
            }
        }
    }

    component NotificationRow: Item {
        id: row
        required property string appName
        required property string summary
        required property string body
        required property string iconPath
        required property string image
        required property string actionsJson
        required property int uid
        required property real timestamp
        required property bool read

        readonly property var actions: {
            try {
                const parsed = JSON.parse(row.actionsJson || "[]");
                return Array.isArray(parsed) ? parsed.filter(a => a && a.id !== "default") : [];
            } catch (e) { return []; }
        }
        readonly property string resolvedIcon: {
            const raw = row.image || row.iconPath || "";
            if (!raw) return "";
            if (raw.startsWith("/") || raw.startsWith("file://") || raw.startsWith("image://")) return raw;
            return Quickshell.iconPath(raw, true) || "";
        }

        implicitHeight: bodyCol.implicitHeight + Math.round(16 * root.d)

        Rectangle {
            anchors.fill: parent
            radius: OverlayLook.roundingSmall
            color: rowHover.hovered ? OverlayLook.colLayer2Hover : !row.read ? OverlayLook.colLayer2 : "transparent"
            Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }
        }
        HoverHandler { id: rowHover }

        RowLayout {
            id: bodyCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(8 * root.d)
            spacing: Math.round(10 * root.d)

            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Math.round(30 * root.d)
                implicitHeight: implicitWidth
                radius: Math.round(8 * root.d)
                color: OverlayLook.colLayer2
                clip: true

                MaterialIcon {
                    anchors.centerIn: parent
                    visible: notifIcon.status !== Image.Ready
                    text: "notifications"
                    iconSize: Math.round(16 * root.d)
                    color: OverlayLook.colPrimary
                }
                Image {
                    id: notifIcon
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: row.resolvedIcon
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(1 * root.d)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(6 * root.d)
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: row.appName || "System"
                        color: OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeFootnote
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: root.friendlyTime(row.timestamp)
                        opacity: rowHover.hovered ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: OverlayLook.feedbackDuration } }
                        color: OverlayLook.colFaint
                        font.family: OverlayLook.fontNumbers
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                }
                Text {
                    Layout.fillWidth: true
                    Layout.rightMargin: Math.round(22 * root.d)
                    elide: Text.ElideRight
                    text: row.summary || ""
                    color: OverlayLook.colOnLayer1
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeBody
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: String(row.body || "").replace(/<[^>]*>/g, "")
                    color: OverlayLook.colSubtext
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeMeta
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: Math.round(4 * root.d)
                    visible: row.actions.length > 0
                    spacing: Math.round(4 * root.d)
                    Repeater {
                        model: row.actions
                        OverlayButton {
                            required property var modelData
                            filled: true
                            size: Math.round(26 * root.d)
                            label: modelData.text || "Action"
                            onClicked: {
                                const uid = row.uid;
                                const actionId = modelData.id;
                                root.later(() => {
                                    const n = NotificationManager.liveNotifs[uid];
                                    if (n && n.actions) {
                                        const act = n.actions.find(a => a.identifier === actionId);
                                        if (act && typeof act.invoke === "function") act.invoke();
                                    }
                                });
                            }
                        }
                    }
                }
            }
        }

        OverlayButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Math.round(4 * root.d)
            size: Math.round(24 * root.d)
            opacity: rowHover.hovered ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: OverlayLook.feedbackDuration } }
            glyph: "close"
            tip: "Dismiss"
            onClicked: {
                const uid = row.uid;
                root.later(() => NotificationManager.dismissNotification(uid));
            }
        }
    }
}
