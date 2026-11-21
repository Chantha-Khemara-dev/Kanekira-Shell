import QtQuick
import Quickshell.Io

// Resolves an image widget source. If `source` is a folder, picks a random
// image from it and rotates every `intervalMs`. Otherwise passes it through.
Item {
    id: resolver
    visible: false

    property string source: ""
    property int intervalMs: 5 * 60 * 1000
    property string resolved: ""
    property var files: []
    property bool isFolder: false

    function cleanPath(p) {
        let s = String(p || "");
        if (s.startsWith("file://")) s = s.substring(7);
        try { s = decodeURIComponent(s); } catch (e) {}
        return s;
    }

    function pickRandom() {
        if (!isFolder || files.length === 0) return;
        if (files.length === 1) { resolved = files[0]; return; }
        let next = resolved;
        while (next === resolved) next = files[Math.floor(Math.random() * files.length)];
        resolved = next;
    }

    function refresh() {
        let p = cleanPath(source);
        files = [];
        if (p === "") { isFolder = false; resolved = ""; return; }
        resolved = /\.(png|jpe?g|webp|gif|svg|bmp)$/i.test(p) ? p : "";
        lister.running = false;
        lister.command = ["sh", "-c", "[ -d \"$1\" ] && find -L \"$1\" -maxdepth 1 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.bmp' \\) | sort || echo __FILE__", "sh", p];
        lister.running = true;
    }

    onSourceChanged: refresh()
    Component.onCompleted: refresh()

    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                if (out === "__FILE__") {
                    resolver.isFolder = false;
                    resolver.resolved = resolver.cleanPath(resolver.source);
                    return;
                }
                resolver.isFolder = true;
                resolver.files = out === "" ? [] : out.split("\n");
                resolver.resolved = "";
                resolver.pickRandom();
            }
        }
    }

    Timer {
        interval: resolver.intervalMs
        repeat: true
        running: resolver.isFolder && resolver.files.length > 1
        onTriggered: resolver.pickRandom()
    }
}
