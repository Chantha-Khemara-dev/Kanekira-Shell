import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    readonly property var popularPkgs: [
        { name: "firefox",           cat: "Browser",  desc: "Fast, privacy-focused web browser" },
        { name: "chromium",          cat: "Browser",  desc: "Open-source web browser" },
        { name: "zen-browser-bin",   cat: "Browser",  desc: "Modern distraction-free browser" },
        { name: "brave-bin",         cat: "Browser",  desc: "Privacy browser with built-in adblocker" },
        { name: "thunderbird",       cat: "Internet", desc: "Email, calendar & news client" },
        { name: "telegram-desktop",  cat: "Chat",     desc: "Fast cloud messaging app" },
        { name: "discord",           cat: "Chat",     desc: "Voice, video & text chat" },
        { name: "vesktop-bin",       cat: "Chat",     desc: "Custom Discord client with Vencord" },
        { name: "spotify-launcher",  cat: "Media",    desc: "Music streaming client" },
        { name: "vlc",               cat: "Media",    desc: "Universal media player" },
        { name: "mpv",               cat: "Media",    desc: "Lightweight hardware-accelerated player" },
        { name: "obs-studio",        cat: "Media",    desc: "Screen recording & live streaming" },
        { name: "kdenlive",          cat: "Media",    desc: "Non-linear video editor" },
        { name: "audacity",          cat: "Media",    desc: "Multi-track audio editor" },
        { name: "gimp",              cat: "Design",   desc: "GNU image manipulation editor" },
        { name: "inkscape",          cat: "Design",   desc: "Vector graphics editor" },
        { name: "krita",             cat: "Design",   desc: "Digital painting & illustration" },
        { name: "blender",           cat: "Design",   desc: "3D modeling & animation suite" },
        { name: "libreoffice-fresh", cat: "Office",   desc: "Full office productivity suite" },
        { name: "obsidian",          cat: "Office",   desc: "Markdown knowledge base & notes" },
        { name: "okular",            cat: "Office",   desc: "Universal document & PDF viewer" },
        { name: "evince",            cat: "Office",   desc: "GNOME PDF document viewer" },
        { name: "gwenview",          cat: "Graphics", desc: "Fast image viewer" },
        { name: "spectacle",         cat: "Utility",  desc: "Screenshot capture utility" },
        { name: "kitty",             cat: "Dev",      desc: "GPU-accelerated terminal emulator" },
        { name: "foot",              cat: "Dev",      desc: "Fast lightweight Wayland terminal" },
        { name: "alacritty",         cat: "Dev",      desc: "Cross-platform GPU terminal" },
        { name: "zed",               cat: "Dev",      desc: "High-performance code editor" },
        { name: "vscodium-bin",      cat: "Dev",      desc: "Open-source VS Code without telemetry" },
        { name: "neovim",            cat: "Dev",      desc: "Hyperextensible Vim-based editor" },
        { name: "dbeaver",           cat: "Dev",      desc: "Universal database tool" },
        { name: "git",               cat: "Dev",      desc: "Distributed version control" },
        { name: "docker",            cat: "Dev",      desc: "Container platform & runtime" },
        { name: "nodejs",            cat: "Dev",      desc: "JavaScript runtime environment" },
        { name: "python",            cat: "Dev",      desc: "Python programming language" },
        { name: "rust",              cat: "Dev",      desc: "Systems programming language" },
        { name: "go",                cat: "Dev",      desc: "Go programming language" },
        { name: "cmake",             cat: "Dev",      desc: "Cross-platform build system" },
        { name: "btop",              cat: "System",   desc: "Modern resource & process monitor" },
        { name: "htop",              cat: "System",   desc: "Interactive process viewer" },
        { name: "fastfetch",         cat: "System",   desc: "Fast system information fetcher" },
        { name: "pavucontrol",       cat: "System",   desc: "PulseAudio / PipeWire volume mixer" },
        { name: "gparted",           cat: "System",   desc: "Disk partition editor" },
        { name: "timeshift",         cat: "System",   desc: "System restore snapshots" },
        { name: "keepassxc",         cat: "Security", desc: "Offline password manager" },
        { name: "qbittorrent",       cat: "Internet", desc: "Open-source BitTorrent client" },
        { name: "filezilla",         cat: "Internet", desc: "FTP & SFTP file client" },
        { name: "steam",             cat: "Gaming",   desc: "PC gaming platform & launcher" },
        { name: "lutris",            cat: "Gaming",   desc: "Open gaming platform for Linux" },
        { name: "heroic-games-launcher-bin", cat: "Gaming", desc: "Epic, GOG & Amazon Games launcher" },
        { name: "prismlauncher",     cat: "Gaming",   desc: "Custom Minecraft launcher" },
        { name: "wine",              cat: "Gaming",   desc: "Windows compatibility layer" }
    ]

    readonly property string appsScript: [
        "awk -F= '",
        "FNR==1 {",
        "  if (fname != \"\" && !nodisp && !hidden && name != \"\" && exec != \"\") {",
        "    print name \"\\t\" icon \"\\t\" comm \"\\t\" exec \"\\t\" isfp \"\\t\" fpid",
        "  }",
        "  fname=FILENAME; nodisp=0; hidden=0; inentry=0; name=\"\"; icon=\"\"; comm=\"\"; exec=\"\"; isfp=0; fpid=\"\";",
        "  if (index(FILENAME, \"flatpak\") > 0) { isfp=1; fpid=FILENAME; sub(/^.*\\//, \"\", fpid); sub(/\\.desktop$/, \"\", fpid); }",
        "}",
        "/^\\[Desktop Entry\\]/ { inentry=1; next }",
        "/^\\[/ { inentry=0; next }",
        "!inentry { next }",
        "/^NoDisplay=true/ { nodisp=1 }",
        "/^Hidden=true/ { hidden=1 }",
        "/^Name=/ && name==\"\" { name=substr($0, 6) }",
        "/^Icon=/ && icon==\"\" { icon=substr($0, 6) }",
        "/^Comment=/ && comm==\"\" { comm=substr($0, 9) }",
        "/^GenericName=/ && comm==\"\" { comm=substr($0, 13) }",
        "/^Exec=/ && exec==\"\" { exec=substr($0, 6); gsub(/%[A-Za-z]/, \"\", exec); gsub(/^[ \\t]+|[ \\t]+$/, \"\", exec) }",
        "END {",
        "  if (fname != \"\" && !nodisp && !hidden && name != \"\" && exec != \"\") {",
        "    print name \"\\t\" icon \"\\t\" comm \"\\t\" exec \"\\t\" isfp \"\\t\" fpid",
        "  }",
        "}' /usr/share/applications/*.desktop /usr/local/share/applications/*.desktop \"$HOME/.local/share/applications\"/*.desktop /var/lib/flatpak/exports/share/applications/*.desktop \"$HOME/.local/share/flatpak/exports/share/applications\"/*.desktop 2>/dev/null | sort -f -u -t$'\\t' -k1,1"
    ].join("\n")

    property string activeTab: "store" // "store" | "all" | "installed"
    property var appEntries: []
    property var repoCatalog: []       // All 15,000+ packages from configured repos
    property var resultPkgs: []        // Explicit AUR/Repo search results
    property var installedMap: ({})
    property int installedPkgCount: 0
    property bool repoSearchActive: false
    property bool loading: false
    property bool scanningApps: false
    property bool loadingCatalog: false

    // Infinite scroll state
    readonly property int batchSize: 40
    property var filteredSource: []
    property int loadedCount: 0

    ListModel {
        id: displayModel
    }

    function cardBg(elevated, hovered) {
        let c = elevated ? ThemeBackend.surface1 : ThemeBackend.surface0;
        if (ThemeBackend.liquidGlass) {
            let a = elevated ? (hovered ? 0.44 : 0.32) : (hovered ? 0.36 : 0.22);
            return Qt.alpha(c, a);
        }
        return hovered ? ThemeBackend.surface1 : c;
    }

    function cardBorder(hovered, accent) {
        if (hovered) return Qt.alpha(accent || ThemeBackend.mauve, 0.55);
        return Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.12 : 0.07);
    }

    function iconSource(ic) {
        if (!ic) return "";
        let name = String(ic).trim();
        if (name === "") return "";
        return name.startsWith("/") ? ("file://" + name) : ("image://icon/" + name);
    }

    function iconFor(name) {
        let aliases = {
            "libreoffice-fresh": "libreoffice-writer",
            "obs-studio": "obs",
            "telegram-desktop": "telegram",
            "spotify-launcher": "spotify",
            "zen-browser-bin": "zen-browser",
            "brave-bin": "brave-desktop",
            "vscodium-bin": "vscodium",
            "vesktop-bin": "vesktop",
            "heroic-games-launcher-bin": "heroic",
            "transmission-gtk": "transmission",
            "prismlauncher": "org.prismlauncher.PrismLauncher"
        };
        return aliases[name] || name;
    }

    function isLibraryLike(name) {
        return /^(lib|python-|perl-|haskell-|ruby-|r-|mingw-|texlive-|ttf-|otf-|noto-|linux-|qt[56]-|kf[56]-|gst-|gstreamer|xorg-|xcb-|vulkan-|mesa-)/.test(name)
            || /-(docs|doc|debug|headers|devel|common|data|libs|lib|lang|i18n)$/.test(name);
    }

    function runInTerminal(script) {
        Quickshell.execDetached([
            "sh", "-c",
            "cmd=\"$1\"; "
            + "if command -v kitty >/dev/null 2>&1; then exec kitty -e sh -c \"$cmd\"; "
            + "elif command -v foot >/dev/null 2>&1; then exec foot sh -c \"$cmd\"; "
            + "elif command -v alacritty >/dev/null 2>&1; then exec alacritty -e sh -c \"$cmd\"; "
            + "elif command -v konsole >/dev/null 2>&1; then exec konsole -e sh -c \"$cmd\"; "
            + "else exec xterm -e sh -c \"$cmd\"; fi",
            "sh", script
        ]);
    }

    function launchApp(execCmd) {
        if (!execCmd) return;
        Quickshell.execDetached(["sh", "-c", execCmd]);
    }

    function installPkg(pkgName) {
        if (!pkgName) return;
        let safe = String(pkgName).replace(/[^a-zA-Z0-9._@+-]/g, "");
        let script = "if command -v paru >/dev/null 2>&1; then paru -S " + safe
            + "; elif command -v yay >/dev/null 2>&1; then yay -S " + safe
            + "; else sudo pacman -S " + safe
            + "; fi; echo ''; read -p 'Press Enter to close...' _";
        runInTerminal(script);
        refreshTimer.restart();
    }

    function removeApp(isFlatpak, flatpakId, pkgName, execCmd) {
        if (isFlatpak && flatpakId) {
            let safeId = String(flatpakId).replace(/[^a-zA-Z0-9._-]/g, "");
            runInTerminal("flatpak uninstall " + safeId + "; echo ''; read -p 'Press Enter to close...' _");
            refreshTimer.restart();
            return;
        }
        if (pkgName) {
            let safe = String(pkgName).replace(/[^a-zA-Z0-9._@+-]/g, "");
            runInTerminal("sudo pacman -Rns " + safe + "; echo ''; read -p 'Press Enter to close...' _");
            refreshTimer.restart();
            return;
        }
        if (execCmd) {
            let binToken = String(execCmd).trim().split(/\s+/)[0].replace(/["']/g, "");
            let safeBin = binToken.replace(/[^a-zA-Z0-9._\/-]/g, "");
            let script = "bin=\"" + safeBin + "\"; "
                + "case \"$bin\" in /*) ;; *) bin=$(command -v \"$bin\" 2>/dev/null) ;; esac; "
                + "pkg=$([ -n \"$bin\" ] && pacman -Qoq \"$bin\" 2>/dev/null | head -n 1); "
                + "if [ -n \"$pkg\" ]; then echo \"Removing package: $pkg\"; sudo pacman -Rns \"$pkg\"; "
                + "else echo \"Could not resolve owning pacman package for: " + safeBin + "\"; fi; "
                + "echo ''; read -p 'Press Enter to close...' _";
            runInTerminal(script);
            refreshTimer.restart();
        }
    }

    function systemUpdate() {
        let script = "if command -v paru >/dev/null 2>&1; then paru -Syu"
            + "; elif command -v yay >/dev/null 2>&1; then yay -Syu"
            + "; else sudo pacman -Syu; fi; "
            + "if command -v flatpak >/dev/null 2>&1; then flatpak update; fi; "
            + "echo ''; read -p 'Press Enter to close...' _";
        runInTerminal(script);
        refreshTimer.restart();
    }

    function buildSourceList() {
        let q = pkgIn.text.trim().toLowerCase();

        if (root.repoSearchActive) {
            return root.resultPkgs.map(p => ({
                display: String(p.name),
                pkg: String(p.name),
                icon: String(root.iconFor(p.name)),
                desc: String(p.desc || ("Package from " + (p.repo || "repository"))),
                badge: String((p.repo || "REPO").toUpperCase()),
                ver: String(p.ver || ""),
                exec: "",
                isFlatpak: false,
                flatpakId: "",
                installed: Boolean(p.installed)
            }));
        }

        let installedList = root.appEntries.map(a => ({
            display: String(a.display),
            pkg: "",
            icon: String(a.icon),
            desc: String(a.desc || a.exec),
            badge: a.isFlatpak ? "FLATPAK" : "APP",
            ver: "",
            exec: String(a.exec),
            isFlatpak: Boolean(a.isFlatpak),
            flatpakId: String(a.flatpakId),
            installed: true
        }));

        // Build full store catalog: Curated popular apps first, then ALL repo packages
        let seen = {};
        let storeList = [];

        for (let i = 0; i < root.popularPkgs.length; i++) {
            let p = root.popularPkgs[i];
            seen[p.name] = true;
            let isInst = Boolean(root.installedMap[p.name]);
            storeList.push({
                display: String(p.name),
                pkg: String(p.name),
                icon: String(root.iconFor(p.name)),
                desc: String(p.desc),
                badge: String(p.cat.toUpperCase()),
                ver: "",
                exec: isInst ? String(p.name) : "",
                isFlatpak: false,
                flatpakId: "",
                installed: isInst
            });
        }

        for (let j = 0; j < root.repoCatalog.length; j++) {
            let r = root.repoCatalog[j];
            if (seen[r.name]) continue;
            seen[r.name] = true;
            let isInst = Boolean(root.installedMap[r.name]) || Boolean(r.installed);
            storeList.push({
                display: String(r.name),
                pkg: String(r.name),
                icon: String(root.iconFor(r.name)),
                desc: String(r.desc || "Repository package"),
                badge: String(r.repo.toUpperCase()),
                ver: String(r.ver || ""),
                exec: "",
                isFlatpak: false,
                flatpakId: "",
                installed: isInst
            });
        }

        let list = [];
        if (root.activeTab === "installed") {
            list = installedList;
        } else if (root.activeTab === "store") {
            list = storeList;
        } else {
            // "all": installed desktop apps + all downloadable store apps
            list = installedList.concat(storeList.filter(it => !it.installed));
        }

        if (q !== "") {
            let exact = [];
            let partial = [];
            for (let k = 0; k < list.length; k++) {
                let it = list[k];
                let dLow = it.display.toLowerCase();
                let pLow = it.pkg.toLowerCase();
                if (dLow.indexOf(q) === 0 || pLow.indexOf(q) === 0) {
                    exact.push(it);
                } else if (dLow.indexOf(q) !== -1 || pLow.indexOf(q) !== -1 || it.desc.toLowerCase().indexOf(q) !== -1 || it.badge.toLowerCase().indexOf(q) !== -1) {
                    partial.push(it);
                }
            }
            return exact.concat(partial);
        }

        return list;
    }

    function rebuildList(keepScroll) {
        let nextList = buildSourceList();
        root.filteredSource = nextList;

        if (keepScroll && displayModel.count > 0) {
            // Keep existing items in place when background catalog finishes loading
            return;
        }

        displayModel.clear();
        root.loadedCount = 0;
        appList.contentY = 0;
        loadMoreBatch();
    }

    function loadMoreBatch() {
        let total = root.filteredSource.length;
        if (root.loadedCount >= total) return;
        let end = Math.min(total, root.loadedCount + root.batchSize);
        for (let i = root.loadedCount; i < end; i++) {
            displayModel.append(root.filteredSource[i]);
        }
        root.loadedCount = end;
    }

    function refreshAll() {
        root.scanningApps = true;
        installedProc.running = false;
        installedProc.running = true;
        appsProc.running = false;
        appsProc.running = true;
        if (root.repoCatalog.length === 0) {
            root.loadingCatalog = true;
            catalogProc.running = false;
            catalogProc.running = true;
        }
    }

    function searchAurAndRepos(q) {
        let term = String(q || "").trim();
        if (term === "") {
            root.repoSearchActive = false;
            root.resultPkgs = [];
            root.loading = false;
            root.rebuildList(false);
            return;
        }
        root.repoSearchActive = true;
        if (pkgProc.running) pkgProc.running = false;
        root.loading = true;
        displayModel.clear();
        root.filteredSource = [];
        root.loadedCount = 0;

        let cmd = "(if command -v paru >/dev/null 2>&1; then paru -Ss --color=never -- \"$1\"; "
            + "elif command -v yay >/dev/null 2>&1; then yay -Ss --color=never -- \"$1\"; "
            + "else pacman -Ss --color=never -- \"$1\"; fi) 2>/dev/null "
            + "| awk 'NR%2==1{repo_pkg=$1; ver=$2; inst=(index($0,\"[installed\")>0?\"1\":\"0\")} "
            + "NR%2==0{gsub(/^[ \\t]+/,\"\",$0); print repo_pkg \"\\t\" ver \"\\t\" inst \"\\t\" $0}' | head -n 200";

        pkgProc.command = ["sh", "-c", cmd, "sh", term];
        pkgProc.running = true;
    }

    Component.onCompleted: {
        root.rebuildList(false);
        root.refreshAll();
    }

    Process {
        id: installedProc
        command: ["sh", "-c", "pacman -Qq 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                let map = {};
                for (let i = 0; i < lines.length; i++) map[lines[i]] = true;
                root.installedMap = map;
                root.installedPkgCount = lines.length;
                if (!root.repoSearchActive) root.rebuildList(displayModel.count > 0);
            }
        }
    }

    Process {
        id: appsProc
        command: ["sh", "-c", root.appsScript]
        stdout: StdioCollector {
            onStreamFinished: {
                root.scanningApps = false;
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                root.appEntries = lines.map(l => {
                    let p = l.split("\t");
                    return {
                        display: p[0] || "",
                        icon: p[1] || "",
                        desc: p[2] || "",
                        exec: p[3] || "",
                        isFlatpak: p[4] === "1",
                        flatpakId: p[5] || ""
                    };
                });
                if (!root.repoSearchActive) root.rebuildList(root.activeTab === "store" && displayModel.count > 0);
            }
        }
    }

    // Loads ALL packages from Arch / CachyOS / Extra / Multilib repos for endless scrolling
    Process {
        id: catalogProc
        command: [
            "sh", "-c",
            "pacman -Ss --color=never \"\" 2>/dev/null | awk 'NR%2==1{repo_pkg=$1; ver=$2; inst=(index($0,\"[installed\")>0?\"1\":\"0\")} NR%2==0{gsub(/^[ \\t]+/,\"\",$0); print repo_pkg \"\\t\" ver \"\\t\" inst \"\\t\" $0}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loadingCatalog = false;
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                let appsFirst = [];
                let libsLater = [];

                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].split("\t");
                    let full = parts[0] || "";
                    if (full === "") continue;
                    let slash = full.indexOf("/");
                    let repo = slash !== -1 ? full.slice(0, slash) : "repo";
                    let name = slash !== -1 ? full.slice(slash + 1) : full;
                    let entry = {
                        repo: repo,
                        name: name,
                        ver: parts[1] || "",
                        installed: parts[2] === "1",
                        desc: parts[3] || ""
                    };
                    if (root.isLibraryLike(name)) libsLater.push(entry);
                    else appsFirst.push(entry);
                }

                root.repoCatalog = appsFirst.concat(libsLater);
                if (!root.repoSearchActive) root.rebuildList(displayModel.count > 0);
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
                    let slash = full.indexOf("/");
                    let repo = slash !== -1 ? full.slice(0, slash) : "repo";
                    let name = slash !== -1 ? full.slice(slash + 1) : full;
                    return {
                        full: full,
                        repo: repo,
                        name: name,
                        ver: parts[1] || "",
                        installed: parts[2] === "1",
                        desc: parts[3] || ""
                    };
                });
                root.rebuildList(false);
            }
        }
    }

    Timer {
        id: filterTimer
        interval: 160
        repeat: false
        onTriggered: {
            if (!root.repoSearchActive) root.rebuildList(false);
        }
    }

    Timer {
        id: refreshTimer
        interval: 15000
        onTriggered: root.refreshAll()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(10)

        // ── 1. Header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(30)
                Layout.preferredHeight: root.s(30)
                radius: root.s(9)
                color: Qt.alpha(ThemeBackend.mauve, 0.18)
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
                Text {
                    anchors.centerIn: parent
                    text: "󰏖"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15)
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "Software Center"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    text: root.loadingCatalog
                        ? "Indexing all repository apps…"
                        : (root.repoCatalog.length.toLocaleString() + " downloadable · " + root.appEntries.length + " installed")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // System Update button
            Rectangle {
                implicitWidth: updRow.implicitWidth + root.s(12)
                implicitHeight: root.s(26)
                radius: root.s(8)
                color: updMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.24) : root.cardBg(false, false)
                border.width: 1
                border.color: root.cardBorder(updMa.containsMouse, ThemeBackend.green)
                Behavior on color { ColorAnimation { duration: 120 } }
                RowLayout {
                    id: updRow
                    anchors.centerIn: parent
                    spacing: root.s(4)
                    Text { text: "󰚰"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: updMa.containsMouse ? ThemeBackend.green : ThemeBackend.subtext1 }
                    Text { text: "Update"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: true; color: updMa.containsMouse ? ThemeBackend.green : ThemeBackend.subtext1 }
                }
                MouseArea {
                    id: updMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.systemUpdate()
                }
            }

            // Refresh button
            Rectangle {
                Layout.preferredWidth: root.s(26)
                Layout.preferredHeight: root.s(26)
                radius: root.s(8)
                color: refMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : root.cardBg(false, false)
                border.width: 1
                border.color: root.cardBorder(refMa.containsMouse, ThemeBackend.mauve)
                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(12)
                    color: (refMa.containsMouse || root.scanningApps || root.loadingCatalog) ? ThemeBackend.mauve : ThemeBackend.subtext0
                    RotationAnimator on rotation {
                        from: 0; to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: root.scanningApps || root.loading || root.loadingCatalog
                    }
                }
                MouseArea {
                    id: refMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.repoCatalog = [];
                        root.refreshAll();
                    }
                }
            }
        }

        // ── 2. Search Bar (Instant Filter across 15,000+ Repos + Enter for AUR) ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(38)
            radius: root.s(11)
            color: root.cardBg(pkgIn.activeFocus, false)
            border.width: 1
            border.color: root.cardBorder(pkgIn.activeFocus || root.repoSearchActive, ThemeBackend.mauve)
            Behavior on border.color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(10)
                anchors.rightMargin: root.s(6)
                spacing: root.s(7)

                Text {
                    text: "󰍉"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: pkgIn.activeFocus ? ThemeBackend.mauve : ThemeBackend.subtext0
                }

                TextInput {
                    id: pkgIn
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    verticalAlignment: TextInput.AlignVCenter
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11.5)
                    clip: true
                    selectByMouse: true
                    onAccepted: root.searchAurAndRepos(text)
                    onTextChanged: {
                        if (text.trim() === "") {
                            root.repoSearchActive = false;
                            root.resultPkgs = [];
                            root.loading = false;
                            root.rebuildList(false);
                        } else if (!root.repoSearchActive) {
                            filterTimer.restart();
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: parent.text === ""
                        text: "Search 15,000+ apps… Enter for AUR"
                        color: ThemeBackend.overlay0
                        font: parent.font
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: pkgIn.text.trim().length > 0
                    implicitWidth: repoBtnTxt.implicitWidth + root.s(12)
                    implicitHeight: root.s(22)
                    radius: root.s(6)
                    color: root.repoSearchActive
                        ? Qt.alpha(ThemeBackend.yellow, 0.28)
                        : (repoBtnMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : Qt.rgba(1, 1, 1, 0.06))
                    border.width: 1
                    border.color: root.repoSearchActive ? Qt.alpha(ThemeBackend.yellow, 0.65) : Qt.alpha(ThemeBackend.mauve, 0.35)
                    Text {
                        id: repoBtnTxt
                        anchors.centerIn: parent
                        text: root.repoSearchActive ? "AUR Active" : "Search AUR"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8.5)
                        font.bold: true
                        color: root.repoSearchActive ? ThemeBackend.yellow : ThemeBackend.mauve
                    }
                    MouseArea {
                        id: repoBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.searchAurAndRepos(pkgIn.text)
                    }
                }

                Rectangle {
                    visible: pkgIn.text.length > 0
                    Layout.preferredWidth: root.s(22)
                    Layout.preferredHeight: root.s(22)
                    radius: root.s(6)
                    color: clearMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(10)
                        color: clearMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0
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
        }

        // ── 3. Filter Tabs (Store / All Apps / Installed) ──
        Rectangle {
            visible: !root.repoSearchActive
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(32)
            radius: root.s(10)
            color: root.cardBg(false, false)
            border.width: 1
            border.color: root.cardBorder(false)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(3)
                spacing: root.s(4)

                Repeater {
                    model: [
                        { id: "store",     icon: "󰏗", label: "Store" },
                        { id: "all",       icon: "󰕮", label: "All Apps" },
                        { id: "installed", icon: "󰄬", label: "Installed" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: root.activeTab === modelData.id
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(7)
                        color: selected
                            ? Qt.alpha(ThemeBackend.mauve, 0.24)
                            : (tabMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: root.s(5)
                            Text {
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(10.5)
                                color: selected ? ThemeBackend.mauve : ThemeBackend.subtext0
                            }
                            Text {
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                font.bold: selected
                                color: selected ? ThemeBackend.text : ThemeBackend.subtext1
                            }
                        }

                        MouseArea {
                            id: tabMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.activeTab !== modelData.id) {
                                    root.activeTab = modelData.id;
                                    root.rebuildList(false);
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── 4. AUR Search Status Bar ──
        RowLayout {
            visible: root.repoSearchActive
            Layout.fillWidth: true
            spacing: root.s(6)
            Text { text: "󰏖"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.yellow }
            Text {
                Layout.fillWidth: true
                text: root.loading ? "Searching Arch / CachyOS / AUR…" : (root.filteredSource.length + " packages found")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9.5)
                font.bold: true
                color: ThemeBackend.subtext1
            }
            Text {
                text: "Back to Store"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9.5)
                font.bold: true
                color: ThemeBackend.mauve
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.repoSearchActive = false;
                        root.resultPkgs = [];
                        root.rebuildList(false);
                    }
                }
            }
        }

        // ── 5. Infinite Scroll App & Package List ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: appList
                anchors.fill: parent
                clip: true
                spacing: root.s(6)
                model: displayModel
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: root.s(360)

                onContentYChanged: {
                    if (root.loadedCount < root.filteredSource.length && contentHeight > height) {
                        if (contentY + height >= contentHeight - root.s(320)) {
                            root.loadMoreBatch();
                        }
                    }
                }

                footer: Item {
                    width: appList.width
                    height: displayModel.count > 0 ? root.s(36) : 0
                    visible: displayModel.count > 0

                    Text {
                        anchors.centerIn: parent
                        text: root.loadedCount < root.filteredSource.length
                            ? ("Showing " + root.loadedCount + " of " + root.filteredSource.length.toLocaleString() + " — scroll for more")
                            : (root.loadingCatalog ? "Loading full repository catalog…" : ("All " + displayModel.count.toLocaleString() + " items shown"))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9.5)
                        color: ThemeBackend.subtext0
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: root.loadedCount < root.filteredSource.length
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.loadMoreBatch()
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.loading || displayModel.count === 0
                    spacing: root.s(6)
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loading ? "󰏖" : "󰍉"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(24)
                        color: ThemeBackend.subtext0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loading
                            ? "Searching repositories & AUR…"
                            : (root.repoSearchActive ? "No packages found" : "No match — press Enter to search AUR")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        color: ThemeBackend.subtext0
                    }
                }

                delegate: Rectangle {
                    id: card
                    required property string display
                    required property string pkg
                    required property string icon
                    required property string desc
                    required property string badge
                    required property string ver
                    required property string exec
                    required property bool isFlatpak
                    required property string flatpakId
                    required property bool installed

                    width: ListView.view.width
                    implicitHeight: pkRow.implicitHeight + root.s(16)
                    radius: root.s(11)
                    color: root.cardBg(false, pkMa.containsMouse)
                    border.width: 1
                    border.color: root.cardBorder(pkMa.containsMouse, ThemeBackend.mauve)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    MouseArea {
                        id: pkMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: (card.exec !== "" || !card.installed) ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (card.installed && card.exec !== "") {
                                root.launchApp(card.exec);
                            } else if (!card.installed) {
                                root.installPkg(card.pkg);
                            }
                        }
                    }

                    RowLayout {
                        id: pkRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: root.s(8)
                        spacing: root.s(9)

                        // App Icon Box
                        Rectangle {
                            Layout.preferredWidth: root.s(36)
                            Layout.preferredHeight: root.s(36)
                            Layout.alignment: Qt.AlignVCenter
                            radius: root.s(10)
                            color: Qt.alpha(ThemeBackend.crust, 0.5)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.08)

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                anchors.margins: root.s(5)
                                source: root.iconSource(card.icon)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                cache: true
                                sourceSize.width: 48
                                sourceSize.height: 48
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: appIcon.status !== Image.Ready
                                text: card.installed ? "󰣆" : "󰏖"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(16)
                                color: card.installed ? ThemeBackend.mauve : ThemeBackend.subtext0
                            }
                        }

                        // Name, Badge & Description
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: root.s(2)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: root.s(6)

                                Text {
                                    Layout.fillWidth: true
                                    text: card.display
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11.5)
                                    font.bold: true
                                    color: ThemeBackend.text
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: card.badge !== ""
                                    implicitWidth: badgeTxt.implicitWidth + root.s(8)
                                    implicitHeight: root.s(15)
                                    radius: root.s(4)
                                    readonly property color bCol: card.badge === "AUR"
                                        ? ThemeBackend.yellow
                                        : (card.isFlatpak ? ThemeBackend.blue : (card.installed ? ThemeBackend.green : ThemeBackend.subtext0))
                                    color: Qt.alpha(bCol, 0.16)
                                    Text {
                                        id: badgeTxt
                                        anchors.centerIn: parent
                                        text: card.badge
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(7.5)
                                        font.bold: true
                                        color: parent.bCol
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: card.desc || " "
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9.5)
                                color: ThemeBackend.subtext0
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }

                        // Action Buttons
                        RowLayout {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: root.s(5)

                            // Open (Installed with Exec)
                            Rectangle {
                                visible: card.installed && card.exec !== ""
                                Layout.preferredWidth: root.s(26)
                                Layout.preferredHeight: root.s(26)
                                radius: root.s(8)
                                color: openMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.28) : Qt.alpha(ThemeBackend.green, 0.14)
                                border.width: 1
                                border.color: Qt.alpha(ThemeBackend.green, openMa.containsMouse ? 0.6 : 0.3)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰐊"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: ThemeBackend.green
                                }
                                MouseArea {
                                    id: openMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.launchApp(card.exec)
                                }
                            }

                            // Remove (Installed)
                            Rectangle {
                                visible: card.installed
                                Layout.preferredWidth: root.s(26)
                                Layout.preferredHeight: root.s(26)
                                radius: root.s(8)
                                color: rmMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.26) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: rmMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.55) : Qt.rgba(1, 1, 1, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰆴"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(11)
                                    color: rmMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0
                                }
                                MouseArea {
                                    id: rmMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.removeApp(card.isFlatpak, card.flatpakId, card.pkg, card.exec)
                                }
                            }

                            // Install (Not Installed)
                            Rectangle {
                                visible: !card.installed
                                implicitWidth: instRow.implicitWidth + root.s(12)
                                implicitHeight: root.s(26)
                                radius: root.s(8)
                                color: instMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.3) : Qt.alpha(ThemeBackend.mauve, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(ThemeBackend.mauve, instMa.containsMouse ? 0.65 : 0.35)
                                RowLayout {
                                    id: instRow
                                    anchors.centerIn: parent
                                    spacing: root.s(4)
                                    Text { text: "󰇚"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.mauve }
                                    Text { text: "Install"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: true; color: ThemeBackend.mauve }
                                }
                                MouseArea {
                                    id: instMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.installPkg(card.pkg)
                                }
                            }
                        }
                    }
                }
            }

            // Floating Back-to-Top Button
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: root.s(10)
                width: root.s(32)
                height: root.s(32)
                radius: root.s(16)
                visible: opacity > 0.01
                opacity: appList.contentY > root.s(360) ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                color: topMa.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mantle, 0.92)
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.mauve, 0.6)
                Text {
                    anchors.centerIn: parent
                    text: "󰁝"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: topMa.containsMouse ? ThemeBackend.crust : ThemeBackend.mauve
                }
                MouseArea {
                    id: topMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: appList.positionViewAtBeginning()
                }
            }
        }
    }
}