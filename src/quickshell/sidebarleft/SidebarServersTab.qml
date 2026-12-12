import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

// Servers tab: manage Docker daemon + MySQL / MSSQL containers.
// Design-first tab: every action shells out to the docker CLI and
// degrades gracefully (daemon off / docker missing / not created).
// Defaults below are dev defaults — change passwords/ports here
// before using them for anything real.
Flickable {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    contentWidth: width
    contentHeight: col.implicitHeight + s(12)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    readonly property bool isBrutal: ThemeBackend.brutalUi

    // ── Docker state (filled by refreshProc) ──────────────────────
    property bool dockerInstalled: false
    property bool daemonUp: false
    property string dockerVersion: ""
    property var containers: ({})
    property bool busy: false
    property int refreshTick: 0

    readonly property var services: [
        { "id": "mysql", "container": "serp-mysql",
          "runCmd": "docker run -d --name serp-mysql --restart unless-stopped -e MYSQL_ROOT_PASSWORD=serpantinum -p 3306:3306 mysql:8.0" },
        { "id": "mssql", "container": "serp-mssql",
          "runCmd": "docker run -d --name serp-mssql --restart unless-stopped -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD='Serpantinum1!' -p 1433:1433 mcr.microsoft.com/mssql/server:2022-latest" }
    ]

    function svcState(container) {
        if (!dockerInstalled) return "noDocker";
        if (!daemonUp) return "daemonDown";
        const c = containers[container];
        if (!c) return "absent";
        return c.state === "running" ? "running" : "stopped";
    }
    readonly property string daemonState: !dockerInstalled ? "noDocker" : (daemonUp ? "running" : "stopped")
    readonly property string mysqlState: svcState("serp-mysql")
    readonly property string mssqlState: svcState("serp-mssql")

    function svcPorts(container) {
        const c = containers[container];
        return (c && c.ports) ? c.ports : "";
    }
    readonly property string mysqlInfo: {
        let _t = refreshTick;
        if (mysqlState === "noDocker") return "Install Docker first to manage containers";
        if (mysqlState === "daemonDown") return "Start the Docker daemon to manage this container";
        if (mysqlState === "absent") return "Create defaults: root · serpantinum · localhost:3306";
        const p = svcPorts("serp-mysql");
        return p ? p : "localhost:3306";
    }
    readonly property string mssqlInfo: {
        let _t = refreshTick;
        if (mssqlState === "noDocker") return "Install Docker first to manage containers";
        if (mssqlState === "daemonDown") return "Start the Docker daemon to manage this container";
        if (mssqlState === "absent") return "Create defaults: sa · Serpantinum1! · localhost:1433";
        const p = svcPorts("serp-mssql");
        return p ? p : "localhost:1433";
    }

    function surfaceFill(level) {
        if (isBrutal) return level === 2 ? "#ffffff" : ThemeBackend.brutalCream;
        if (ThemeBackend.liquidGlass)
            return Qt.alpha(ThemeBackend.surface0, level === 2 ? 0.42 : (level === 1 ? 0.28 : 0.18));
        return Qt.alpha(ThemeBackend.surface0, level === 2 ? 0.85 : (level === 1 ? 0.62 : 0.45));
    }

    function refresh() {
        if (refreshProc.running) return;
        refreshProc.running = true;
    }

    function runAction(cmd) {
        if (busy) return;
        busy = true;
        actionProc.command = ["bash", "-c", cmd];
        actionProc.running = false;
        actionProc.running = true;
    }

    function daemonToggle() {
        if (daemonState === "running") runAction("pkexec systemctl stop docker");
        else if (daemonState === "stopped") runAction("pkexec systemctl start docker");
    }

    function svcToggle(id) {
        const st = id === "mysql" ? mysqlState : mssqlState;
        let svc = null;
        for (let i = 0; i < services.length; i++) if (services[i].id === id) svc = services[i];
        if (!svc) return;
        if (st === "running") runAction("docker stop " + svc.container);
        else if (st === "stopped") runAction("docker start " + svc.container);
        else if (st === "absent") runAction(svc.runCmd);
    }

    function svcRemove(id) {
        let svc = null;
        for (let i = 0; i < services.length; i++) if (services[i].id === id) svc = services[i];
        if (svc) runAction("docker rm -f " + svc.container);
    }

    function notifyFail() {
        Quickshell.execDetached([
            "serpantinum-core", "notify",
            "--app", "Servers",
            "--urgency", "normal",
            "--",
            "Servers",
            "Docker command failed. Is the daemon running?"
        ]);
    }

    Process {
        id: refreshProc
        running: false
        command: ["bash", "-c",
            "if ! command -v docker >/dev/null 2>&1; then echo INSTALLED=0; exit 0; fi; " +
            "echo INSTALLED=1; " +
            "docker --version | sed -E 's/.*version ([0-9.]+).*/VER=\\1/'; " +
            "if docker info >/dev/null 2>&1; then echo DAEMON=1; " +
            "docker ps -a --format '{{.Names}}|{{.State}}|{{.Image}}|{{.Ports}}'; " +
            "else echo DAEMON=0; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                let installed = false, daemon = false, ver = "";
                let conts = {};
                const lines = (this.text || "").split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln === "INSTALLED=1") installed = true;
                    else if (ln === "DAEMON=1") daemon = true;
                    else if (ln.indexOf("VER=") === 0) ver = ln.substring(4);
                    else if (ln.indexOf("|") > 0) {
                        const parts = ln.split("|");
                        if (parts.length >= 2) conts[parts[0]] = { "state": parts[1], "image": parts[2] || "", "ports": parts[3] || "" };
                    }
                }
                root.dockerInstalled = installed;
                root.daemonUp = daemon;
                root.dockerVersion = ver;
                root.containers = conts;
                root.refreshTick++;
            }
        }
    }

    Process {
        id: actionProc
        running: false
        onExited: (code) => {
            root.busy = false;
            if (code !== 0) root.notifyFail();
            root.refresh();
        }
    }

    Timer {
        interval: 4000
        running: root.visible
        repeat: true
        onTriggered: root.refresh()
    }

    onVisibleChanged: if (visible) refresh()
    Component.onCompleted: refresh()

    // ── Shared bits ───────────────────────────────────────────────
    component StatusPill: Rectangle {
        id: pill
        required property string state
        readonly property bool brutal: ThemeBackend.brutalUi
        implicitWidth: pillText.implicitWidth + s(16)
        implicitHeight: s(20)
        radius: height / 2
        border.width: brutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: brutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.25)
        color: state === "running" ? "#6ee7b7"
             : state === "stopped" ? ThemeBackend.brutalCoral
             : state === "absent" ? ThemeBackend.brutalYellow
             : (brutal ? "#ffffff" : ThemeBackend.surface1)
        Text {
            id: pillText
            anchors.centerIn: parent
            text: pill.state === "running" ? "Running"
                : pill.state === "stopped" ? "Stopped"
                : pill.state === "absent" ? "Not created"
                : pill.state === "daemonDown" ? "Daemon off" : "No Docker"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(9)
            font.bold: true
            color: (pill.state === "running" || pill.state === "stopped" || pill.state === "absent")
                   ? ThemeBackend.brutalInk
                   : (pill.brutal ? ThemeBackend.brutalInk : ThemeBackend.text)
        }
    }

    component ActionButton: Rectangle {
        id: btn
        required property string label
        required property string kind   // "primary" | "stop" | "ghost"
        required property bool enabledState
        signal clicked()
        readonly property bool brutal: ThemeBackend.brutalUi
        implicitHeight: s(30)
        radius: height / 2
        border.width: brutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: brutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.3)
        color: !enabledState ? (brutal ? ThemeBackend.brutalCreamAlt : ThemeBackend.surface1)
             : kind === "primary" ? (brutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
             : kind === "stop" ? (ma.containsMouse ? ThemeBackend.brutalCoral : "#ffffff")
             : (ma.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
        opacity: enabledState ? 1.0 : 0.55
        transform: Translate { y: ma.pressed && enabledState ? s(1) : 0 }
        Text {
            anchors.centerIn: parent
            text: btn.label
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(11)
            font.bold: true
            color: !btn.enabledState ? (btn.brutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0)
                 : btn.kind === "primary" ? (btn.brutal ? "#ffffff" : ThemeBackend.crust2)
                 : ThemeBackend.brutalInk
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.enabledState
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    component ServiceCard: Rectangle {
        id: card
        required property string chipText
        required property color chipColor
        required property color chipTextColor
        required property string title
        required property string subtitle
        required property string state
        required property string infoText
        required property bool busy
        signal mainAction()
        signal removeAction()

        readonly property bool brutal: ThemeBackend.brutalUi
        readonly property bool exists: state === "running" || state === "stopped"
        readonly property bool canAct: !busy && (state === "running" || state === "stopped" || state === "absent")
        readonly property string mainLabel: busy ? "Working…"
            : state === "running" ? "Stop"
            : state === "stopped" ? "Start"
            : state === "absent" ? "Create & start"
            : state === "daemonDown" ? "Daemon off" : "No Docker"
        readonly property string mainKind: state === "absent" ? "primary" : (state === "running" ? "stop" : "primary")

        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + s(24)
        radius: s(14)
        color: brutal ? "#ffffff" : root.surfaceFill(1)
        border.width: brutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: brutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.22)
        layer.enabled: brutal
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: s(3)
            shadowHorizontalOffset: s(3)
        }

        ColumnLayout {
            id: inner
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: s(12)
            spacing: s(10)

            RowLayout {
                Layout.fillWidth: true
                spacing: s(10)

                Rectangle {
                    Layout.preferredWidth: chipLabel.implicitWidth + s(16)
                    Layout.preferredHeight: s(24)
                    radius: s(8)
                    color: card.chipColor
                    border.width: card.brutal ? ThemeBackend.brutalBorderWidth : 1
                    border.color: card.brutal ? ThemeBackend.brutalInk : Qt.alpha(card.chipColor, 0.6)
                    Text {
                        id: chipLabel
                        anchors.centerIn: parent
                        text: card.chipText
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        font.bold: true
                        color: card.chipTextColor
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(1)
                    Text {
                        text: card.title
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(13)
                        font.bold: true
                        color: card.brutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    }
                    Text {
                        text: card.subtitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        color: card.brutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                    }
                }

                StatusPill { state: card.state }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: s(8)

                ActionButton {
                    Layout.fillWidth: true
                    label: card.mainLabel
                    kind: card.mainKind
                    enabledState: card.canAct
                    onClicked: card.mainAction()
                }
                ActionButton {
                    visible: card.exists
                    label: "Remove"
                    kind: "ghost"
                    enabledState: !card.busy
                    implicitWidth: removeLabel.implicitWidth + s(24)
                    onClicked: card.removeAction()
                }
            }

            Text {
                Layout.fillWidth: true
                text: card.infoText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(10)
                elide: Text.ElideRight
                color: card.brutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
            }
        }
        // Remove button label measurer (ActionButton centers its own text;
        // width hook reads this hidden twin's implicit width)
        Text {
            id: removeLabel
            visible: false
            text: "Remove"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(11)
            font.bold: true
        }
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: s(12)

        // ── Section label ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: s(2)
            Layout.rightMargin: s(2)
            spacing: s(6)

            Text {
                text: "󰁌"
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(12)
                color: ThemeBackend.brutalPurple
            }
            Text {
                text: "SERVERS"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(9)
                font.bold: true
                font.letterSpacing: 1.0
                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
            }
            Item { Layout.fillWidth: true }
            ActionButton {
                label: "Refresh"
                kind: "ghost"
                enabledState: !root.busy
                implicitWidth: refreshLabel.implicitWidth + s(24)
                onClicked: root.refresh()
            }
        }
        Text {
            id: refreshLabel
            visible: false
            text: "Refresh"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(11)
            font.bold: true
        }

        // ── Docker daemon card ────────────────────────────────────
        Rectangle {
            id: daemonCard
            Layout.fillWidth: true
            implicitHeight: daemonInner.implicitHeight + s(24)
            radius: s(14)
            color: root.isBrutal ? "#ffffff" : root.surfaceFill(1)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.22)
            layer.enabled: root.isBrutal
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: s(3)
                shadowHorizontalOffset: s(3)
            }

            ColumnLayout {
                id: daemonInner
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: s(12)
                spacing: s(10)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(10)

                    Rectangle {
                        Layout.preferredWidth: dockerChipLabel.implicitWidth + s(16)
                        Layout.preferredHeight: s(24)
                        radius: s(8)
                        color: "#2496ED"
                        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha("#2496ED", 0.6)
                        Text {
                            id: dockerChipLabel
                            anchors.centerIn: parent
                            text: "Docker"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(10)
                            font.bold: true
                            color: "#ffffff"
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: s(1)
                        Text {
                            text: "Docker Engine"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(13)
                            font.bold: true
                            color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        }
                        Text {
                            text: root.dockerInstalled
                                  ? ("Daemon" + (root.dockerVersion ? " · v" + root.dockerVersion : "") + " · container runtime")
                                  : "Container runtime"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(10)
                            color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                        }
                    }

                    StatusPill { state: root.daemonState }
                }

                ActionButton {
                    Layout.fillWidth: true
                    visible: root.dockerInstalled
                    label: root.busy ? "Working…"
                         : (root.daemonState === "running" ? "Stop daemon" : "Start daemon")
                    kind: root.daemonState === "running" ? "stop" : "primary"
                    enabledState: !root.busy
                    onClicked: root.daemonToggle()
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.dockerInstalled
                    text: "Install: sudo pacman -S docker && sudo systemctl enable --now docker"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(10)
                    wrapMode: Text.WordWrap
                    color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                }
            }
        }

        // ── MySQL container ───────────────────────────────────────
        ServiceCard {
            chipText: "MySQL"
            chipColor: "#F29111"
            chipTextColor: ThemeBackend.brutalInk
            title: "MySQL 8"
            subtitle: "mysql:8.0 · port 3306"
            state: root.mysqlState
            infoText: root.mysqlInfo
            busy: root.busy
            onMainAction: root.svcToggle("mysql")
            onRemoveAction: root.svcRemove("mysql")
        }

        // ── MSSQL container ───────────────────────────────────────
        ServiceCard {
            chipText: "MSSQL"
            chipColor: "#CC292B"
            chipTextColor: "#ffffff"
            title: "SQL Server 2022"
            subtitle: "mssql/server:2022-latest · port 1433"
            state: root.mssqlState
            infoText: root.mssqlInfo
            busy: root.busy
            onMainAction: root.svcToggle("mssql")
            onRemoveAction: root.svcRemove("mssql")
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: s(2)
            Layout.rightMargin: s(2)
            text: "Create defaults (ports, dev passwords) live at the top of SidebarServersTab.qml — edit before real use."
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(9)
            wrapMode: Text.WordWrap
            color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
        }
    }
}
