import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

ColumnLayout {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }
    spacing: s(8)

    // Curated catalog of apps that are not installed yet. Every name exists in
    // the configured Arch repositories, so one click can install it with pacman.
    readonly property var popularPkgs: [
        { name: "firefox", desc: "Web browser" },
        { name: "chromium", desc: "Web browser (Chromium)" },
        { name: "thunderbird", desc: "Email client" },
        { name: "epiphany", desc: "GNOME web browser" },
        { name: "libreoffice-fresh", desc: "Office suite" },
        { name: "gimp", desc: "Image editor" },
        { name: "inkscape", desc: "Vector graphics editor" },
        { name: "krita", desc: "Digital painting" },
        { name: "blender", desc: "3D creation suite" },
        { name: "vlc", desc: "Media player" },
        { name: "mpv", desc: "Media player (minimal)" },
        { name: "audacity", desc: "Audio editor" },
        { name: "kdenlive", desc: "Video editor" },
        { name: "obs-studio", desc: "Screen recording / streaming" },
        { name: "kitty", desc: "Terminal emulator" },
        { name: "alacritty", desc: "Terminal emulator (GPU)" },
        { name: "neovim", desc: "Text editor" },
        { name: "git", desc: "Version control" },
        { name: "htop", desc: "Process monitor" },
        { name: "btop", desc: "System monitor" },
        { name: "fastfetch", desc: "System information" },
        { name: "steam", desc: "Game launcher" },
        { name: "lutris", desc: "Game launcher" },
        { name: "wine", desc: "Windows compatibility layer" },
        { name: "qbittorrent", desc: "Torrent client" },
        { name: "transmission-gtk", desc: "Torrent client" },
        { name: "keepassxc", desc: "Password manager" },
        { name: "filezilla", desc: "FTP client" },
        { name: "pavucontrol", desc: "PulseAudio control" },
        { name: "timeshift", desc: "System snapshots" },
        { name: "gparted", desc: "Disk partition editor" },
        { name: "okular", desc: "Document viewer" },
        { name: "evince", desc: "PDF viewer" },
        { name: "gwenview", desc: "Image viewer" },
        { name: "spectacle", desc: "Screenshot tool" },
        { name: "nodejs", desc: "JavaScript runtime" },
        { name: "python", desc: "Python language" },
        { name: "go", desc: "Go language" },
        { name: "rust", desc: "Rust language" },
        { name: "cmake", desc: "Build system" },
        { name: "telegram-desktop", desc: "Messaging" }
    ]

    // Reads every visible .desktop entry so all installed apps show up with
    // their real icon. The owning pacman package is resolved from the Exec
    // binary, which lets us offer uninstall for those rows too.
    readonly property string appsScript: [
        "for f in /usr/share/applications/*.desktop $HOME/.local/share/applications/*.desktop; do",
        "  [ -f \"$f\" ] || continue",
        "  grep -q '^NoDisplay=true' \"$f\" && continue",
        "  grep -q '^Hidden=true' \"$f\" && continue",
        "  n=$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-)",
        "  ic=$(grep -m1 '^Icon=' \"$f\" | cut -d= -f2-)",
        "  dc=$(grep -m1 '^Comment=' \"$f\" | cut -d= -f2-)",
        "  ex=$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2- | awk '{print $1}' | sed 's/%[A-Za-z]*//g')",
        "  [ -n \"$n\" ] || continue",
        "  pkg=\"\"",
        "  if [ -n \"$ex\" ]; then",
        "    case \"$ex\" in /*) bin=\"$ex\" ;; *) bin=$(command -v \"$ex\" 2>/dev/null) ;; esac",
        "    [ -n \"$bin\" ] && pkg=$(pacman -Qoq \"$bin\" 2>/dev/null | head -n 1)",
        "  fi",
        "  printf '%s\\t%s\\t%s\\t%s\\t%s\\t1\\n' \"$pkg\" \"$n\" \"$ic\" \"$dc\" \"$ex\"",
        "done",
        "exit 0"
    ].join("\n")

    property var appEntries: []
    property var resultPkgs: []
    property var installedNames: []
    property bool searchActive: false
    property bool loading: false

    function iconSource(ic) {
        if (!ic) return "";
        let name = String(ic);
        return name.startsWith("/") ? ("file://" + name) : ("image://icon/" + name);
    }

    function iconFor(name) {
        let aliases = {
            "libreoffice-fresh": "libreoffice-writer",
            "obs-studio": "obs",
            "telegram-desktop": "telegram-desktop",
            "transmission-gtk": "transmission",
            "epiphany": "epiphany",
            "wine": "wine",
            "python": "python"
        };
        return aliases[name] || name;
    }

    // Installed .desktop apps first, then the remaining catalog entries.
    readonly property var displayedPkgs: {
        if (root.searchActive) {
            return root.resultPkgs.map(p => Object.assign({}, p, {
                display: p.name,
                icon: root.iconFor(p.name),
                pkg: p.name
            }));
        }
        let fromDesktop = {};
        root.appEntries.forEach(a => { if (a.pkg) fromDesktop[a.pkg] = true; });
        let apps = root.appEntries.map(a => ({
            full: a.display,
            name: a.pkg,
            display: a.display,
            icon: a.icon,
            desc: a.desc,
            exec: a.exec,
            pkg: a.pkg,
            installed: true
        }));
        let extras = root.popularPkgs.filter(p => !fromDesktop[p.name]).map(p => ({
            full: p.name,
            name: p.name,
            display: p.name,
            icon: root.iconFor(p.name),
            desc: p.desc,
            exec: "",
            pkg: p.name,
            installed: root.installedNames.indexOf(p.name) !== -1
        }));
        return apps.concat(extras);
    }

    function refreshInstalled() {
        installedProc.running = false;
        installedProc.running = true;
        appsProc.running = false;
        appsProc.running = true;
    }

    function searchPkgs(q) {
        let term = String(q || "").trim();
        root.searchActive = true;
        if (term === "") {
            root.resultPkgs = [];
            root.loading = false;
            return;
        }
        if (pkgProc.running) pkgProc.running = false;
        root.loading = true;
        pkgProc.command = ["sh", "-c", "pacman -Ss -- \"$1\" 2>/dev/null | awk 'NR%2==1{repo_pkg=$1; ver=$2; inst=(index($0,\"[installed\")>0?\"1\":\"0\")} NR%2==0{gsub(/^[ \\t]+/,\"\",$0); print repo_pkg \"\\t\" ver \"\\t\" inst \"\\t\" $0}' | head -n 30", "sh", term];
        pkgProc.running = true;
    }

    Component.onCompleted: root.refreshInstalled()

    Process {
        id: installedProc
        command: ["sh", "-c", "pacman -Q 2>/dev/null | awk '{print $1}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.installedNames = text.trim() === "" ? [] : text.trim().split("\n");
            }
        }
    }

    Process {
        id: appsProc
        command: ["sh", "-c", root.appsScript]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                root.appEntries = lines.map(l => {
                    let p = l.split("\t");
                    return {
                        pkg: p[0] || "",
                        display: p[1] || "",
                        icon: p[2] || "",
                        desc: p[3] || "",
                        exec: p[4] || ""
                    };
                });
            }
        }
    }

    Process {
        id: pkgProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                root.resultPkgs = lines.map(l => {
                    let parts = l.split("\t");
                    let full = parts[0] || "";
                    let name = full.indexOf("/") !== -1 ? full.split("/")[1] : full;
                    return { full: full, name: name, ver: parts[1] || "", installed: parts[2] === "1", desc: parts[3] || "" };
                });
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.s(38)
        radius: root.s(11)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
        border.width: 1
        border.color: pkgIn.activeFocus ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.65) : Qt.rgba(1, 1, 1, 0.08)
        Behavior on border.color { ColorAnimation { duration: 140 } }

        // Search icon
        Text {
            anchors.left: parent.left
            anchors.leftMargin: root.s(11)
            anchors.verticalCenter: parent.verticalCenter
            text: "󰏖"
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(14)
            color: pkgIn.activeFocus ? ThemeBackend.mauve : ThemeBackend.subtext0
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        TextInput {
            id: pkgIn
            anchors.fill: parent
            anchors.leftMargin: root.s(32)
            anchors.rightMargin: root.s(30)
            verticalAlignment: TextInput.AlignVCenter
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            clip: true
            selectByMouse: true
            onAccepted: root.searchPkgs(text)
            onTextChanged: {
                if (text === "") {
                    root.searchActive = false;
                    root.resultPkgs = [];
                    root.loading = false;
                }
            }

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: parent.text === ""
                text: "Search packages… press Enter"
                color: ThemeBackend.overlay0
                font: parent.font
            }
        }

        // Clear button
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: root.s(7)
            anchors.verticalCenter: parent.verticalCenter
            width: root.s(20)
            height: root.s(20)
            radius: root.s(6)
            visible: pkgIn.text.length > 0
            color: clearMa.containsMouse ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9) : Qt.rgba(1, 1, 1, 0.06)
            Text {
                anchors.centerIn: parent
                text: "󰆴"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(9)
                color: ThemeBackend.subtext0
            }
            MouseArea {
                id: clearMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { pkgIn.text = ""; pkgIn.forceActiveFocus(); }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !root.searchActive
        spacing: root.s(6)
        Text {
            text: "󰕮"
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(11)
            color: ThemeBackend.mauve
        }
        Text {
            Layout.fillWidth: true
            text: "ALL APPS"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(9)
            font.bold: true
            color: ThemeBackend.subtext0
            font.letterSpacing: 1
        }
        Text {
            text: root.appEntries.length + " installed"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(9)
            color: ThemeBackend.overlay0
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.s(6)
        model: root.displayedPkgs

        Text {
            anchors.centerIn: parent
            visible: root.loading || root.displayedPkgs.length === 0
            text: root.loading ? "Searching packages..." : (root.searchActive ? "No packages found" : "No apps to show")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0
        }

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            implicitHeight: pkRow.implicitHeight + root.s(16)
            radius: root.s(11)
            color: pkMa.containsMouse ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.95) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
            border.width: 1
            border.color: pkMa.containsMouse ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35) : Qt.rgba(1, 1, 1, 0.05)
            Behavior on color { ColorAnimation { duration: 130 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }

            RowLayout {
                id: pkRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(8)
                spacing: root.s(9)

                // Icon container
                Rectangle {
                    Layout.preferredWidth: root.s(30)
                    Layout.preferredHeight: root.s(30)
                    Layout.alignment: Qt.AlignVCenter
                    radius: root.s(9)
                    color: Qt.rgba(1, 1, 1, 0.06)

                    Item {
                        anchors.fill: parent
                        anchors.margins: root.s(3)
                        Image {
                            id: appIcon
                            anchors.fill: parent
                            source: root.iconSource(modelData.icon)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: appIcon.status !== Image.Ready
                            text: "◆"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            color: ThemeBackend.subtext0
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(2)
                    Text {
                        Layout.fillWidth: true
                        text: modelData.display || modelData.full
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.desc || " "
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }

                // Status pill
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    visible: modelData.installed
                    radius: root.s(6)
                    implicitHeight: root.s(18)
                    implicitWidth: statusTxt.implicitWidth + root.s(12)
                    color: Qt.rgba(ThemeBackend.green.r, ThemeBackend.green.g, ThemeBackend.green.b, 0.16)
                    border.width: 1
                    border.color: Qt.rgba(ThemeBackend.green.r, ThemeBackend.green.g, ThemeBackend.green.b, 0.30)
                    Text {
                        id: statusTxt
                        anchors.centerIn: parent
                        text: "INSTALLED"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8)
                        font.bold: true
                        color: ThemeBackend.green
                    }
                }

                // Hover chevron
                Text {
                    Layout.alignment: Qt.AlignVCenter
                    visible: pkMa.containsMouse
                    text: "󰅁"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(12)
                    color: ThemeBackend.mauve
                }
            }

            MouseArea {
                id: pkMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (modelData.installed) {
                        if (modelData.pkg) {
                            let cmd = "sudo pacman -Rns " + modelData.pkg + "; read -p 'Press Enter...'";
                            Quickshell.execDetached(["kitty", "-e", "sh", "-c", cmd]);
                        } else if (modelData.exec) {
                            Quickshell.execDetached(["sh", "-c", modelData.exec]);
                        }
                    } else {
                        let cmd = "sudo pacman -S " + modelData.name + "; read -p 'Press Enter...'";
                        Quickshell.execDetached(["kitty", "-e", "sh", "-c", cmd]);
                    }
                    refreshTimer.restart();
                }
            }
        }
    }

    // The terminal is detached, so refresh the app list and installed badges
    // a bit after a click instead of tracking its exit status.
    Timer {
        id: refreshTimer
        interval: 30000
        onTriggered: root.refreshInstalled()
    }
}
