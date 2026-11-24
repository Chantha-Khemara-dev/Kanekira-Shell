pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../../"
import "../"

StyledOverlayWidget {
    id: root

    readonly property string target: {
        const t = String(Config.getSetting("overlay.network.target", "cloudflare"));
        return ["cloudflare", "google", "router"].includes(t) ? t : "cloudflare";
    }
    options: [
        { key: "overlay.network.target", label: "Measure against", fallback: "cloudflare",
            choices: [{ value: "cloudflare", label: "Cloudflare" }, { value: "google", label: "Google" }, { value: "router", label: "Router" }] }
    ]

    property string iface: ""
    property string gateway: ""
    readonly property bool online: root.iface.length > 0
    readonly property string host: !root.online ? ""
        : root.target === "router" ? root.gateway
        : root.target === "google" ? "8.8.8.8" : "1.1.1.1"
    readonly property int port: root.target === "router" ? 80 : 443
    readonly property string targetName: root.target === "router" ? "Router" : root.target === "google" ? "Google" : "Cloudflare"

    property list<real> samples: []
    readonly property int keep: 60
    onHostChanged: root.samples = []

    readonly property var stats: {
        const recent = root.samples.slice(-30);
        const ok = recent.filter(v => v >= 0);
        const last = ok.length > 0 ? ok[ok.length - 1] : -1;
        let jitter = 0;
        for (let i = 1; i < ok.length; i++)
            jitter += Math.abs(ok[i] - ok[i - 1]);
        return {
            last: last,
            jitter: ok.length > 1 ? jitter / (ok.length - 1) : 0,
            loss: recent.length > 0 ? (recent.length - ok.length) / recent.length : 0,
            lostNow: root.samples.length > 0 && root.samples[root.samples.length - 1] < 0
        };
    }

    readonly property real ceiling: {
        let worst = 0;
        for (const v of root.samples) worst = Math.max(worst, v);
        return Math.max(40, Math.ceil(worst * 1.5 / 20) * 20);
    }
    readonly property list<real> trace: root.samples.map(v => v < 0 ? 1 : Math.min(1, v / root.ceiling))

    function sample(line: string): void {
        const us = Number(line.trim());
        if (!isFinite(us)) return;
        const next = root.samples.slice(-(root.keep - 1));
        next.push(us < 0 ? -1 : us / 1000);
        root.samples = next;
    }
    function ms(v: real): string { return v < 10 ? v.toFixed(1) : String(Math.round(v)); }

    property real downRate: 0
    property real upRate: 0
    property real _rx: -1
    property real _tx: -1
    property real _at: 0
    function rate(bytes: real): string {
        const units = ["B/s", "KB/s", "MB/s", "GB/s"];
        let value = Math.max(0, bytes);
        let unit = 0;
        while (value >= 1024 && unit < units.length - 1) {
            value /= 1024;
            unit++;
        }
        return value.toFixed(unit > 0 && value < 100 ? 1 : 0) + " " + units[unit];
    }

    FileView {
        id: routes
        path: "/proc/net/route"
        printErrors: false
        onLoaded: {
            let best = null;
            for (const line of ((typeof text === "function" ? text() : text) || "").split("\n").slice(1)) {
                const f = line.trim().split(/\s+/);
                if (f.length < 7 || f[1] !== "00000000") continue;
                if (!best || Number(f[6]) < Number(best[6])) best = f;
            }
            root.iface = best ? best[0] : "";
            const g = best ? best[2] : "";
            root.gateway = g.length === 8 ? [6, 4, 2, 0].map(i => parseInt(g.substr(i, 2), 16)).join(".") : "";
        }
    }

    FileView {
        id: traffic
        path: "/proc/net/dev"
        printErrors: false
        onLoaded: {
            const line = ((typeof text === "function" ? text() : text) || "").split("\n").find(l => l.trim().startsWith(root.iface + ":"));
            if (!line || !root.online) {
                root.downRate = 0;
                root.upRate = 0;
                return;
            }
            const f = line.slice(line.indexOf(":") + 1).trim().split(/\s+/);
            const rx = Number(f[0]);
            const tx = Number(f[8]);
            const now = Date.now();
            if (root._rx >= 0 && now > root._at) {
                root.downRate = Math.max(0, rx - root._rx) * 1000 / (now - root._at);
                root.upRate = Math.max(0, tx - root._tx) * 1000 / (now - root._at);
            }
            root._rx = rx;
            root._tx = tx;
            root._at = now;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.visible
        onTriggered: {
            routes.reload();
            traffic.reload();
        }
    }

    Instantiator {
        model: root.visible && root.host.length > 0 ? [root.host] : []
        delegate: Process {
            required property string modelData
            running: true
            command: ["bash", "-c", `export LC_ALL=C
f="\${XDG_RUNTIME_DIR:-/tmp}/serp-latency.$$"
trap 'exit 0' TERM INT HUP
trap 'rm -f "$f"' EXIT
exec 9<> <(:)
while :; do
  s=$EPOCHREALTIME
  if timeout 2 bash -c 'exec 3<>"/dev/tcp/$1/$2"' _ "$1" "$2" 2>"$f"; then ok=1
  else err=; read -r err < "$f"; [[ $err == *refused* ]] && ok=1 || ok=0; fi
  e=$EPOCHREALTIME
  if (( ok )); then echo $(( 10#\${e//[.,]/} - 10#\${s//[.,]/} )); else echo -1; fi
  read -t 1 -u 9
done`, "_", modelData, String(root.port)]
            stdout: SplitParser { onRead: data => root.sample(data) }
        }
    }

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(300 * root.d)
        implicitHeight: Math.round(220 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(8 * root.d)

            Rectangle {
                id: card
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: OverlayLook.roundingNormal
                color: OverlayLook.colRecessed
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: card.width
                        height: card.height
                        radius: card.radius
                    }
                }

                OverlayGraph {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.top: readout.bottom
                    anchors.topMargin: Math.round(6 * root.d)
                    visible: root.online
                    values: root.trace
                    points: root.keep
                    color: root.stats.last >= 150 || root.stats.loss > 0.1 ? OverlayLook.colError : OverlayLook.colPrimary
                    fillOpacity: 0.22
                }

                Column {
                    id: readout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Math.round(12 * root.d)
                    spacing: 0
                    Row {
                        spacing: Math.round(6 * root.d)
                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.online ? "network_ping" : "signal_disconnected"
                            iconSize: Math.round(16 * root.d)
                            fill: 1
                            color: root.online ? OverlayLook.colPrimary : OverlayLook.colSubtext
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.online ? `Latency to ${root.targetName}` : "Offline"
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeMeta
                            font.weight: Font.DemiBold
                        }
                    }
                    Row {
                        spacing: Math.round(4 * root.d)
                        Text {
                            id: figure
                            text: !root.online || root.stats.last < 0 ? "--" : root.ms(root.stats.last)
                            color: root.stats.last >= 150 ? OverlayLook.colError : OverlayLook.colOnLayer1
                            font.family: OverlayLook.fontNumbers
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: OverlayLook.typeFigure
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.baseline: figure.baseline
                            visible: figure.text !== "--"
                            text: "ms"
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeMeta
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: root.online
                        text: root.stats.lostNow ? "No reply"
                            : root.samples.length < 2 ? "Measuring..."
                            : `Jitter ${root.ms(root.stats.jitter)} ms  ·  Loss ${Math.round(root.stats.loss * 100)}%`
                        color: root.stats.lostNow || root.stats.loss > 0.1 ? OverlayLook.colError : OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(4 * root.d)
                Repeater {
                    model: [
                        { glyph: "arrow_downward", label: "Down", value: root.downRate },
                        { glyph: "arrow_upward", label: "Up", value: root.upRate }
                    ]
                    Rectangle {
                        id: flow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.round(40 * root.d)
                        radius: OverlayLook.roundingSmall
                        color: OverlayLook.colRecessed
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(10 * root.d)
                            anchors.rightMargin: Math.round(10 * root.d)
                            spacing: Math.round(6 * root.d)
                            MaterialIcon {
                                text: flow.modelData.glyph
                                iconSize: Math.round(16 * root.d)
                                color: OverlayLook.colPrimary
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: flow.modelData.label
                                color: OverlayLook.colSubtext
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeFootnote
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: root.online ? root.rate(flow.modelData.value) : "--"
                                color: OverlayLook.colOnLayer1
                                font.family: OverlayLook.fontNumbers
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: OverlayLook.typeMeta
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }
}
