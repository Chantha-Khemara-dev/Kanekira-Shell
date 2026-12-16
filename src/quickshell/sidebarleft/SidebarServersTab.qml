import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

// Servers tab: manage database engines on this machine.
// Auto-detects, per engine (MySQL/MariaDB, MSSQL, PostgreSQL):
//   - a native systemd service (mysql/mariadb, mssql-server, postgresql)
//   - or a Docker container (ours: serp-mysql/serp-mssql/serp-postgres,
//     or any container whose image matches the engine)
// Only engines actually detected are shown; when the Docker daemon
// is up, undetected engines offer one-click container creation.
// Re-probes every 4s while visible, so start/stop shows live.
// Container-create defaults below are dev defaults — change
// passwords/ports here before using them for anything real.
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
    property string serverTab: "all"

    property var natives: ({})

    readonly property var services: [
        { "id": "mysql", "container": "serp-mysql", "port": 3306,
          "runCmd": "docker run -d --name serp-mysql --restart unless-stopped -e MYSQL_ROOT_PASSWORD=serpantinum -p 3306:3306 mysql:8.0" },
        { "id": "mssql", "container": "serp-mssql", "port": 1433,
          "runCmd": "docker run -d --name serp-mssql --restart unless-stopped -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD='Serpantinum1!' -p 1433:1433 mcr.microsoft.com/mssql/server:2022-latest" },
        { "id": "postgres", "container": "serp-postgres", "port": 5432,
          "runCmd": "docker run -d --name serp-postgres --restart unless-stopped -e POSTGRES_PASSWORD=serpantinum -p 5432:5432 postgres:16-alpine" }
    ]
    readonly property var defaultServices: ({ "mysql": "mysql", "mssql": "mssql-server", "postgres": "postgresql" })

    function serviceOf(id) {
        for (let i = 0; i < services.length; i++) if (services[i].id === id) return services[i];
        return null;
    }
    function nativeOf(id) { return natives[id] || null; }
    function containerOf(id) {
        const svc = serviceOf(id);
        if (svc && containers[svc.container]) return containers[svc.container];
        for (const name in containers) {
            const img = String(containers[name].image || "").toLowerCase();
            if (id === "mysql" && (img.indexOf("mysql") >= 0 || img.indexOf("mariadb") >= 0)) return containers[name];
            if (id === "mssql" && (img.indexOf("mssql/server") >= 0 || img.indexOf("sqlservr") >= 0)) return containers[name];
            if (id === "postgres" && img.indexOf("postgres") >= 0) return containers[name];
        }
        return null;
    }
    // "native" (systemd service wins) | "docker" | "none"
    function engineSource(id) {
        const n = nativeOf(id);
        if (n && n.installed) return "native";
        if (containerOf(id)) return "docker";
        return "none";
    }
    function engineState(id) {
        const src = engineSource(id);
        if (src === "native") return nativeOf(id).active ? "running" : "stopped";
        if (src === "docker") return containerOf(id).state === "running" ? "running" : "stopped";
        if (!dockerInstalled) return "noDocker";
        if (!daemonUp) return "daemonDown";
        return "absent";
    }
    function engineSubtitle(id) {
        const src = engineSource(id);
        const svc = serviceOf(id);
        if (src === "native") {
            const n = nativeOf(id);
            return "Native · " + (n.service || defaultServices[id]) + (n.version ? " v" + n.version : "") + " · port " + svc.port;
        }
        if (src === "docker") {
            const c = containerOf(id);
            return (c.image || svc.container) + (c.ports ? " · " + c.ports : "");
        }
        if (id === "mysql") return "mysql:8.0 · port 3306";
        if (id === "mssql") return "mssql/server:2022-latest · port 1433";
        return "postgres:16-alpine · port 5432";
    }
    function engineInfo(id) {
        const src = engineSource(id);
        const svc = serviceOf(id);
        if (src === "native") return "Native install on this machine · localhost:" + svc.port;
        if (src === "docker") {
            const c = containerOf(id);
            return "Container " + c.name + (c.ports ? " · " + c.ports : " · localhost:" + svc.port);
        }
        if (engineState(id) === "absent") {
            if (id === "mysql") return "Create defaults: root · serpantinum · localhost:3306";
            if (id === "mssql") return "Create defaults: sa · Serpantinum1! · localhost:1433";
            return "Create defaults: postgres · serpantinum · localhost:5432";
        }
        return "Install the engine natively (systemd service) or start Docker to create a container";
    }
    function engineVisible(id) {
        return engineSource(id) !== "none" || daemonUp;
    }

    readonly property string daemonState: !dockerInstalled ? "noDocker" : (daemonUp ? "running" : "stopped")
    readonly property string mysqlState: engineState("mysql")
    readonly property string mssqlState: engineState("mssql")
    readonly property string postgresState: engineState("postgres")
    readonly property string mysqlSubtitle: engineSubtitle("mysql")
    readonly property string mssqlSubtitle: engineSubtitle("mssql")
    readonly property string postgresSubtitle: engineSubtitle("postgres")
    readonly property string mysqlInfo: engineInfo("mysql")
    readonly property string mssqlInfo: engineInfo("mssql")
    readonly property string postgresInfo: engineInfo("postgres")
    readonly property bool mysqlCardVisible: engineVisible("mysql")
    readonly property bool mssqlCardVisible: engineVisible("mssql")
    readonly property bool postgresCardVisible: engineVisible("postgres")
    readonly property bool anyEngineVisible: mysqlCardVisible || mssqlCardVisible || postgresCardVisible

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
        // Session may predate `usermod -aG docker` membership: newgrp
        // re-enters the group for this command (no-op cost when the
        // session already has it, member needs no group password).
        let eff = cmd;
        if (eff.indexOf("docker ") === 0) {
            eff = eff + ' || newgrp docker -c "' + cmd.replace(/["$`\\]/g, "\\$&") + '"';
        }
        actionProc.command = ["bash", "-c", eff];
        actionProc.running = false;
        actionProc.running = true;
    }

    function daemonToggle() {
        if (daemonState === "running") runAction("pkexec systemctl stop docker");
        else if (daemonState === "stopped") runAction("pkexec systemctl start docker");
    }

    function svcToggle(id) {
        const svc = serviceOf(id);
        if (!svc) return;
        const src = engineSource(id);
        if (src === "native") {
            const n = nativeOf(id);
            const unit = n.service || defaultServices[id];
            runAction("pkexec systemctl " + (n.active ? "stop " : "start ") + unit);
            return;
        }
        if (src === "docker") {
            const c = containerOf(id);
            runAction("docker " + (c.state === "running" ? "stop " : "start ") + c.name);
            return;
        }
        if (engineState(id) === "absent") runAction(svc.runCmd);
    }

    function svcRemove(id) {
        if (engineSource(id) !== "docker") return;
        const c = containerOf(id);
        if (c) runAction("docker rm -f " + c.name);
    }

    function engineCanRemove(id) { return engineSource(id) === "docker"; }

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
            "probe_native() { id=$1; shift; inst=0; act=0; used=''; def=$1; " +
            "for s in \"$@\"; do " +
            "if systemctl cat \"$s\" >/dev/null 2>&1; then inst=1; used=$s; fi; " +
            "if [ \"$(systemctl is-active \"$s\" 2>/dev/null)\" = active ]; then inst=1; act=1; used=$s; fi; " +
            "done; " +
            "case $id in " +
            "mysql) command -v mysqld mariadbd mysql mariadb >/dev/null 2>&1 && inst=1;; " +
            "mssql) [ -x /opt/mssql/bin/sqlservr ] && inst=1;; " +
            "postgres) command -v postgres psql >/dev/null 2>&1 && inst=1;; " +
            "esac; " +
            "[ -n \"$used\" ] || used=$def; echo \"NATIVE|$id|$inst|$act|$used\"; }; " +
            "probe_native mysql mysql mariadb mysqld; " +
            "probe_native mssql mssql-server; " +
            "probe_native postgres postgresql postgresql-16 postgresql-15 postgresql-17 postgresql-14; " +
            "v=$( (mysql --version || mariadbd --version || true) 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1); [ -n \"$v\" ] && echo \"NVER|mysql|$v\"; " +
            "v=$(pacman -Q mssql-server 2>/dev/null | awk '{print $2}'); [ -n \"$v\" ] && echo \"NVER|mssql|$v\"; " +
            "v=$( (postgres --version || psql --version || true) 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -1); [ -n \"$v\" ] && echo \"NVER|postgres|$v\"; " +
            "if ! command -v docker >/dev/null 2>&1; then echo INSTALLED=0; exit 0; fi; " +
            "echo INSTALLED=1; " +
            "docker --version | sed -E 's/.*version ([0-9.]+).*/VER=\\1/'; " +
            // Gate every docker CLI probe behind is-active: with socket-activated
            // dockerd, a bare `docker info` would wake the daemon on every refresh.
            "if systemctl is-active --quiet docker.service && docker info >/dev/null 2>&1; then echo DAEMON=1; " +
            "docker ps -a --format '{{.Names}}|{{.State}}|{{.Image}}|{{.Ports}}'; " +
            "elif systemctl is-active --quiet docker.service && newgrp docker -c 'docker info' >/dev/null 2>&1; then echo DAEMON=1; " +
            "newgrp docker -c \"docker ps -a --format '{{.Names}}|{{.State}}|{{.Image}}|{{.Ports}}'\"; " +
            "else echo DAEMON=0; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                let installed = false, daemon = false, ver = "";
                let conts = {};
                let nats = {};
                const lines = (this.text || "").split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const ln = lines[i].trim();
                    if (ln === "INSTALLED=1") installed = true;
                    else if (ln === "DAEMON=1") daemon = true;
                    else if (ln.indexOf("VER=") === 0) ver = ln.substring(4);
                    else if (ln.indexOf("NATIVE|") === 0) {
                        const p = ln.split("|");
                        if (p.length >= 5) nats[p[1]] = { "installed": p[2] === "1", "active": p[3] === "1", "service": p[4], "version": (nats[p[1]] && nats[p[1]].version) || "" };
                    } else if (ln.indexOf("NVER|") === 0) {
                        const p = ln.split("|");
                        if (p.length >= 3) {
                            if (!nats[p[1]]) nats[p[1]] = { "installed": true, "active": false, "service": "", "version": "" };
                            nats[p[1]].version = p[2];
                        }
                    } else if (ln.indexOf("|") > 0) {
                        const parts = ln.split("|");
                        if (parts.length >= 2) conts[parts[0]] = { "name": parts[0], "state": parts[1], "image": parts[2] || "", "ports": parts[3] || "" };
                    }
                }
                root.dockerInstalled = installed;
                root.daemonUp = daemon;
                root.dockerVersion = ver;
                root.containers = conts;
                root.natives = nats;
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
                 : btn.kind === "primary" ? (btn.brutal ? "#ffffff" : ThemeBackend.onColor(ThemeBackend.mauve))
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


    component TabPill: Rectangle {
        id: tabBtn
        required property string label
        required property bool active
        property bool showDot: false
        property bool dotUp: false
        property string badgeText: ""
        signal clicked()
        readonly property bool brutal: ThemeBackend.brutalUi

        Layout.fillWidth: true
        implicitHeight: s(28)
        radius: height / 2
        border.width: brutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: brutal
            ? ThemeBackend.brutalInk
            : (active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.25))
        color: active
            ? (brutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
            : (brutal
                ? (tabMa.containsMouse ? ThemeBackend.brutalYellow : ThemeBackend.brutalCream)
                : (tabMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.16) : ThemeBackend.surface1))
        transform: Translate { y: tabMa.pressed ? s(1) : 0 }
        layer.enabled: brutal
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: s(2)
            shadowHorizontalOffset: s(2)
        }

        Row {
            anchors.centerIn: parent
            spacing: s(5)

            Rectangle {
                visible: tabBtn.showDot
                anchors.verticalCenter: parent.verticalCenter
                width: s(6)
                height: s(6)
                radius: width / 2
                color: tabBtn.dotUp ? "#6ee7b7" : ThemeBackend.brutalCoral
                border.width: tabBtn.brutal ? 1 : 0
                border.color: ThemeBackend.brutalInk
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: tabBtn.label
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(10)
                font.bold: true
                color: tabBtn.active
                    ? (tabBtn.brutal ? "#ffffff" : ThemeBackend.onColor(ThemeBackend.mauve))
                    : (tabBtn.brutal ? ThemeBackend.brutalInk : ThemeBackend.text)
            }

            Text {
                visible: tabBtn.badgeText !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: tabBtn.badgeText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(9)
                font.bold: true
                color: tabBtn.active
                    ? (tabBtn.brutal ? "#ffffff" : ThemeBackend.onColor(ThemeBackend.mauve))
                    : (tabBtn.brutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0)
            }
        }

        MouseArea {
            id: tabMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tabBtn.clicked()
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
        property bool canRemove: false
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
                    visible: card.canRemove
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

        // ── Category tabs ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: s(6)

            TabPill {
                label: "System"
                active: root.serverTab === "system"
                showDot: true
                dotUp: root.daemonUp
                onClicked: root.serverTab = "system"
            }

            TabPill {
                label: "SQL"
                active: root.serverTab === "sql"
                badgeText: String((root.mysqlCardVisible ? 1 : 0) + (root.mssqlCardVisible ? 1 : 0) + (root.postgresCardVisible ? 1 : 0))
                onClicked: root.serverTab = "sql"
            }

            TabPill {
                label: "All"
                active: root.serverTab === "all"
                onClicked: root.serverTab = "all"
            }
        }

        // ── Docker daemon card ────────────────────────────────────
        Rectangle {
            id: daemonCard
            visible: root.serverTab === "system" || root.serverTab === "all"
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

        // ── MySQL / MariaDB (native service or Docker container) ──
        ServiceCard {
            visible: (root.serverTab === "sql" || root.serverTab === "all") && root.mysqlCardVisible
            chipText: "MySQL"
            chipColor: "#F29111"
            chipTextColor: ThemeBackend.brutalInk
            title: "MySQL / MariaDB"
            subtitle: root.mysqlSubtitle
            state: root.mysqlState
            infoText: root.mysqlInfo
            busy: root.busy
            canRemove: root.engineCanRemove("mysql")
            onMainAction: root.svcToggle("mysql")
            onRemoveAction: root.svcRemove("mysql")
        }

        // ── SQL Server (native mssql-server or Docker container) ──
        ServiceCard {
            visible: (root.serverTab === "sql" || root.serverTab === "all") && root.mssqlCardVisible
            chipText: "MSSQL"
            chipColor: "#CC292B"
            chipTextColor: "#ffffff"
            title: "SQL Server"
            subtitle: root.mssqlSubtitle
            state: root.mssqlState
            infoText: root.mssqlInfo
            busy: root.busy
            canRemove: root.engineCanRemove("mssql")
            onMainAction: root.svcToggle("mssql")
            onRemoveAction: root.svcRemove("mssql")
        }

        // ── PostgreSQL (native service or Docker container) ──────
        ServiceCard {
            visible: (root.serverTab === "sql" || root.serverTab === "all") && root.postgresCardVisible
            chipText: "Postgres"
            chipColor: "#336791"
            chipTextColor: "#ffffff"
            title: "PostgreSQL"
            subtitle: root.postgresSubtitle
            state: root.postgresState
            infoText: root.postgresInfo
            busy: root.busy
            canRemove: root.engineCanRemove("postgres")
            onMainAction: root.svcToggle("postgres")
            onRemoveAction: root.svcRemove("postgres")
        }

        Text {
            visible: (root.serverTab === "sql" || root.serverTab === "all") && !root.anyEngineVisible
            Layout.fillWidth: true
            Layout.leftMargin: s(2)
            Layout.rightMargin: s(2)
            text: "No database engines detected on this machine. Install one natively (systemd service) or as a Docker container and it will appear here automatically."
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(10)
            wrapMode: Text.WordWrap
            color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: s(2)
            Layout.rightMargin: s(2)
            text: "Detects native systemd services and Docker containers on this machine, refreshed every 4s. Container-create defaults (ports, dev passwords) live at the top of SidebarServersTab.qml — edit before real use."
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(9)
            wrapMode: Text.WordWrap
            color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
        }
    }
}
