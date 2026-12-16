import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Flickable {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    contentWidth: width
    contentHeight: col.implicitHeight + s(12)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var cfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }

    readonly property bool showClockWeather: cfg.showClockWeather !== false
    readonly property bool showWeekStrip: cfg.showWeekStrip !== false
    readonly property bool showCrypto: cfg.showCrypto !== false
    readonly property bool showWorldClock: cfg.showWorldClock !== false
    readonly property bool showWallpapers: cfg.showWallpapers !== false
    readonly property bool showQuickNote: cfg.showQuickNote === true

    property date now: new Date()
    readonly property string dayKey: Qt.formatDate(root.now, "yyyy-MM-dd")
    readonly property int minuteKey: root.now.getHours() * 60 + root.now.getMinutes()
    property int weekOffset: 0
    property bool _syncingNote: false

    // Crisp, guaranteed-readable semantic accents on dark themes
    readonly property color colGreen: "#a6e3a1"
    readonly property color colRed:   "#f38ba8"
    readonly property color colGold:  "#f9e2af"
    readonly property color colBlue:  "#89b4fa"

    readonly property bool isBrutal: ThemeBackend.brutalUi

    function surfaceFill(level) {
        if (root.isBrutal) {
            return level === 2 ? "#ffffff" : ThemeBackend.brutalCream;
        }
        if (ThemeBackend.liquidGlass) {
            return Qt.alpha(ThemeBackend.surface0, level === 2 ? 0.42 : (level === 1 ? 0.28 : 0.18));
        }
        return Qt.alpha(ThemeBackend.surface0, level === 2 ? 0.85 : (level === 1 ? 0.62 : 0.45));
    }

    function subtleBorder(active, accent) {
        if (active) return Qt.alpha(accent || ThemeBackend.mauve, 0.55);
        return Qt.rgba(1, 1, 1, 0.06);
    }

    readonly property string greetingText: {
        let h = root.now.getHours();
        if (h < 5) return "Late Night";
        if (h < 12) return "Good Morning";
        if (h < 17) return "Good Afternoon";
        if (h < 21) return "Good Evening";
        return "Good Night";
    }

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        onTriggered: root.now = new Date()
    }

    readonly property int volPct: {
        try {
            if (typeof Audio !== "undefined" && Audio.defaultSink && Audio.defaultSink.audio) {
                return Math.round((Audio.defaultSink.audio.volume || 0) * 100);
            }
        } catch (e) {}
        return 0;
    }

    // ── Crypto Fetch (CoinGecko public API) ──
    property var cryptoCoins: [
        { id: "bitcoin", symbol: "BTC", price: 0, change: 0, spark: [] },
        { id: "ethereum", symbol: "ETH", price: 0, change: 0, spark: [] }
    ]
    property bool cryptoLoading: false

    function fetchCrypto() {
        if (cryptoProc.running) return;
        cryptoLoading = true;
        let ids = (cfg.cryptoCoins && cfg.cryptoCoins.trim() !== "") ? cfg.cryptoCoins.trim() : "bitcoin,ethereum";
        let url = "https://api.coingecko.com/api/v3/coins/markets?vs_currency=usd&ids=" + encodeURIComponent(ids) + "&sparkline=true&price_change_percentage=24h";
        cryptoProc.command = ["curl", "-fsSL", "--max-time", "8", url];
        cryptoProc.running = true;
    }

    Process {
        id: cryptoProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.cryptoLoading = false;
                try {
                    let arr = JSON.parse(text);
                    if (Array.isArray(arr) && arr.length > 0) {
                        root.cryptoCoins = arr.map(c => ({
                            id: c.id || "",
                            symbol: String(c.symbol || "").toUpperCase(),
                            price: Number(c.current_price || 0),
                            change: Number(c.price_change_percentage_24h || 0),
                            spark: (c.sparkline_in_7d && Array.isArray(c.sparkline_in_7d.price)) ? c.sparkline_in_7d.price.slice(-24) : []
                        }));
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 180000
        running: root.visible && root.showCrypto
        repeat: true
        onTriggered: root.fetchCrypto()
    }

    // ── Local Wallpapers Fetch ──
    property var wallpaperFiles: []
    function loadWallpapers() {
        if (wpProc.running) return;
        let dir = (typeof Config !== "undefined" ? (Config.getSetting("wallpaperDir", "") || Config.getSetting("wallpaper_dir", "")) : "")
            || Quickshell.env("WALLPAPER_DIR")
            || (Quickshell.env("HOME") + "/Pictures/Wallpapers");
        let thumbDir = (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/serpantinum/wallpaper/thumbs";
        wpProc.command = [
            "sh", "-c",
            "[ -d \"$1\" ] && find -L \"$1\" -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) | LC_ALL=C sort | head -n 16 | while IFS= read -r f; do b=\"${f##*/}\"; if [ -f \"$2/$b\" ]; then printf '%s|%s\\n' \"$2/$b\" \"$f\"; else printf '%s|%s\\n' \"$f\" \"$f\"; fi; done",
            "sh", dir, thumbDir
        ];
        wpProc.running = true;
    }

    Process {
        id: wpProc
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim();
                root.wallpaperFiles = out === "" ? [] : out.split("\n");
            }
        }
    }

    // ── World Clock Helper ──
    readonly property var worldCities: {
        if (Array.isArray(cfg.worldCities) && cfg.worldCities.length > 0) return cfg.worldCities;
        return [
            { name: "Phnom Penh", offset: 7, local: true },
            { name: "London",     offset: 0, local: false },
            { name: "New York",   offset: -5, local: false },
            { name: "Tokyo",      offset: 9, local: false }
        ];
    }

    function cityTimeObj(offsetHours) {
        let _mk = root.minuteKey;
        let _dk = root.dayKey.split("-");
        let localBase = new Date(Number(_dk[0]), Number(_dk[1]) - 1, Number(_dk[2]), Math.floor(_mk / 60), _mk % 60);
        let utcMs = localBase.getTime() + (localBase.getTimezoneOffset() * 60000);
        let d = new Date(utcMs + offsetHours * 3600000);
        let hh = String(d.getHours()).padStart(2, "0");
        let mm = String(d.getMinutes()).padStart(2, "0");
        // Follow the global 12h/24h clock setting like the main clocks do.
        let timeStr = hh + ":" + mm;
        if (typeof DateTime !== "undefined" && DateTime.is12Hour) {
            let h12 = d.getHours() % 12;
            if (h12 === 0) h12 = 12;
            timeStr = h12 + ":" + mm + " " + (d.getHours() >= 12 ? "PM" : "AM");
        }
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        let dd = String(d.getDate()).padStart(2, "0");
        let mo = String(d.getMonth() + 1).padStart(2, "0");
        let sign = offsetHours >= 0 ? "+" : "-";
        let absH = String(Math.abs(Math.trunc(offsetHours))).padStart(2, "0");
        return {
            time: timeStr,
            sub: days[d.getDay()] + " " + dd + "/" + mo + " · GMT" + sign + absH,
            isNight: d.getHours() < 6 || d.getHours() >= 19
        };
    }

    // ── Week Strip Helper ──
    readonly property var weekDays: {
        let _dk = root.dayKey.split("-");
        let base = new Date(Number(_dk[0]), Number(_dk[1]) - 1, Number(_dk[2]));
        let dow = base.getDay();
        let sunday = new Date(base.getTime() - dow * 86400000 + root.weekOffset * 7 * 86400000);
        let labels = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];
        let res = [];
        for (let i = 0; i < 7; i++) {
            let d = new Date(sunday.getTime() + i * 86400000);
            res.push({
                label: labels[i],
                dayNum: d.getDate(),
                monthLabel: Qt.formatDate(d, "MMMM yyyy"),
                isToday: d.getFullYear() === base.getFullYear() && d.getMonth() === base.getMonth() && d.getDate() === base.getDate()
            });
        }
        return res;
    }

    Component.onCompleted: {
        if (root.visible && showCrypto) fetchCrypto();
        if (root.visible && showWallpapers) loadWallpapers();
        root._syncingNote = true;
        quickNoteEdit.text = root.cfg.quickNote || "";
        root._syncingNote = false;
    }

    onVisibleChanged: {
        if (visible && showCrypto && (cryptoCoins.length === 0 || cryptoCoins[0].price === 0)) fetchCrypto();
        if (visible && showWallpapers && wallpaperFiles.length === 0) loadWallpapers();
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: root.s(12)

        // ══════════════════════════════════════════════
        // 1. SLEEK HERO: CLOCK + WEATHER + QUICK BAR
        // ══════════════════════════════════════════════
        Rectangle {
            Layout.fillWidth: true
            visible: root.showClockWeather
            implicitHeight: heroCol.implicitHeight + root.s(26)
            radius: root.s(16)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.22)
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.mauve, ThemeBackend.liquidGlass ? 0.14 : 0.16) }
                GradientStop { position: 1.0; color: root.isBrutal ? "#ffffff" : root.surfaceFill(1) }
            }

            // Neo-brutal hard offset shadow (brutal only)
            layer.enabled: root.isBrutal && root.visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                id: heroCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(13)
                spacing: root.s(12)

                // Top Row: Clock (Left) & Weather (Right)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(10)

                    // Left: Greeting + Time + Date
                    ColumnLayout {
                        spacing: root.s(1)

                        Text {
                            text: root.greetingText.toUpperCase()
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(8.5)
                            font.bold: true
                            font.letterSpacing: 1.2
                            color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                        }

                        RowLayout {
                            spacing: root.s(4)
                            Text {
                                text: Qt.formatTime(root.now, "h:mm")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(36)
                                font.weight: root.isBrutal ? Font.Black : Font.Bold
                                color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            }
                            ColumnLayout {
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: root.s(6)
                                spacing: 0
                                Text {
                                    text: Qt.formatTime(root.now, "AP")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9.5)
                                    font.bold: true
                                    color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                                }
                                Text {
                                    text: Qt.formatTime(root.now, "ss")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9)
                                    color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                                }
                            }
                        }

                        Text {
                            text: Qt.formatDate(root.now, "ddd, dd MMM")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Right: Compact Weather Block (click to refresh)
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: wCol.implicitWidth + root.s(20)
                        implicitHeight: wCol.implicitHeight + root.s(16)
                        radius: root.s(12)
                        color: root.isBrutal ? (wTap.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (wTap.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.05))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Behavior on color { ColorAnimation { duration: 130 } }

                        ColumnLayout {
                            id: wCol
                            anchors.centerIn: parent
                            spacing: root.s(2)

                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                spacing: root.s(6)
                                Text {
                                    text: (typeof Weather !== "undefined" && Weather.currentIcon) ? Weather.currentIcon : "󰖐"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(22)
                                    color: (typeof Weather !== "undefined" && Weather.currentHex) ? Weather.currentHex : root.colBlue
                                }
                                Text {
                                    text: (typeof Weather !== "undefined" && Weather.currentTempFormatted) ? Weather.currentTempFormatted : "--°"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(18)
                                    font.bold: true
                                    color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignRight
                                Layout.maximumWidth: root.s(125)
                                text: (typeof Weather !== "undefined" && Weather.data && Weather.data.desc) ? Weather.data.desc : "Weather"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9.5)
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignRight
                                readonly property var wd: (typeof Weather !== "undefined" && Weather.data) ? Weather.data : ({})
                                visible: wd.humidity !== undefined || wd.feels_like !== undefined
                                spacing: root.s(6)
                                Text {
                                    visible: parent.wd.humidity !== undefined
                                    text: "󰖎 " + parent.wd.humidity + "%"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8.5)
                                    color: root.colBlue
                                }
                                Text {
                                    visible: parent.wd.feels_like !== undefined
                                    text: "󰔏 " + parent.wd.feels_like + "°"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8.5)
                                    color: root.colGold
                                }
                            }
                        }

                        MouseArea {
                            id: wTap
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof Weather !== "undefined" && typeof Weather.fetch === "function") Weather.fetch(true);
                            }
                        }
                    }
                }

                // Bottom Utility Strip: Volume Bar + Settings
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(8)

                    Text {
                        text: root.volPct === 0 ? "󰖁" : (root.volPct < 50 ? "󰖀" : "󰕾")
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(13)
                        color: root.volPct === 0 ? root.colRed : (root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: root.isBrutal ? root.s(9) : root.s(5)
                        radius: root.isBrutal ? root.s(5) : root.s(3)
                        color: root.isBrutal ? "#ffffff" : Qt.rgba(1, 1, 1, 0.08)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        clip: true

                        Rectangle {
                            height: parent.height
                            width: Math.round(parent.width * Math.min(1, Math.max(0, root.volPct / 100)))
                            radius: parent.radius
                            color: root.volPct === 0 ? root.colRed : (root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk
                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        text: root.volPct + "%"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9.5)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext1
                        Layout.preferredWidth: root.s(28)
                        horizontalAlignment: Text.AlignRight
                    }

                    Rectangle {
                        width: root.s(26)
                        height: root.s(26)
                        radius: root.s(8)
                        color: root.isBrutal ? (setMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (setMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.25) : Qt.rgba(1, 1, 1, 0.06))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(13)
                            color: root.isBrutal ? ThemeBackend.brutalInk : (setMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext1)
                        }
                        MouseArea {
                            id: setMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "settings"]);
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // 2. CLEAN WEEK CALENDAR STRIP
        // ══════════════════════════════════════════════
        Rectangle {
            Layout.fillWidth: true
            visible: root.showWeekStrip
            implicitHeight: weekCol.implicitHeight + root.s(18)
            radius: root.s(14)
            color: root.surfaceFill(1)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0
            border.color: ThemeBackend.brutalInk
            layer.enabled: root.isBrutal && root.visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                id: weekCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(10)
                spacing: root.s(8)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    Text {
                        text: root.weekDays.length > 3 ? root.weekDays[3].monthLabel : Qt.formatDate(root.now, "MMMM yyyy")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                    }

                    Rectangle {
                        visible: root.weekOffset !== 0
                        implicitWidth: todTxt.implicitWidth + root.s(10)
                        implicitHeight: root.s(18)
                        radius: root.s(9)
                        color: root.isBrutal ? ThemeBackend.brutalPurple : Qt.alpha(ThemeBackend.mauve, 0.22)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text {
                            id: todTxt
                            anchors.centerIn: parent
                            text: "Today"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(8.5)
                            font.bold: true
                            color: root.isBrutal ? "#ffffff" : ThemeBackend.mauve
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.weekOffset = 0
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: root.s(22); height: root.s(22); radius: root.s(11)
                        color: root.isBrutal ? (prevWMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (prevWMa.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { anchors.centerIn: parent; text: "‹"; font.pixelSize: root.s(15); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                        MouseArea { id: prevWMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.weekOffset-- }
                    }
                    Rectangle {
                        width: root.s(22); height: root.s(22); radius: root.s(11)
                        color: root.isBrutal ? (nextWMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (nextWMa.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { anchors.centerIn: parent; text: "›"; font.pixelSize: root.s(15); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                        MouseArea { id: nextWMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.weekOffset++ }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)

                    Repeater {
                        model: root.weekDays
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(46)
                            radius: root.s(11)
                            color: modelData.isToday
                                ? (root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
                                : (root.isBrutal
                                    ? (dayHov.containsMouse ? "#ffffff" : "transparent")
                                    : (dayHov.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"))
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk
                            Behavior on color { ColorAnimation { duration: 130 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: root.s(2)
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.label
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9)
                                    font.bold: modelData.isToday
                                    color: modelData.isToday ? (root.isBrutal ? "#ffffff" : ThemeBackend.crust) : (root.isBrutal ? (dayHov.containsMouse ? ThemeBackend.brutalInkSub : ThemeBackend.brutalOnCreamSub) : ThemeBackend.subtext0)
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.dayNum
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(13)
                                    font.bold: modelData.isToday
                                    color: modelData.isToday ? (root.isBrutal ? "#ffffff" : ThemeBackend.crust) : (root.isBrutal ? (dayHov.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalOnCream) : ThemeBackend.text)
                                }
                            }

                            MouseArea {
                                id: dayHov
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { if (root.weekOffset !== 0) root.weekOffset = 0; }
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // 3. CRYPTO MARKETS (CRISP & BORDERLESS-FEEL)
        // ══════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showCrypto
            spacing: root.s(6)

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.s(2)
                Layout.rightMargin: root.s(2)
                spacing: root.s(6)

                Text { text: "󰠓"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: root.colGold }
                Text {
                    text: "CRYPTO"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    font.bold: true
                    font.letterSpacing: 1.0
                    color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "󰑐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(12)
                    color: (cRefMa.containsMouse || root.cryptoLoading) ? root.colGold : ThemeBackend.subtext0
                    RotationAnimator on rotation {
                        from: 0; to: 360
                        duration: 850
                        loops: Animation.Infinite
                        running: root.cryptoLoading
                    }
                    MouseArea {
                        id: cRefMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.fetchCrypto()
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: coinListCol.implicitHeight + root.s(8)
                radius: root.s(14)
                color: root.surfaceFill(1)
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0
                border.color: ThemeBackend.brutalInk
                layer.enabled: root.isBrutal && root.visible
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: ThemeBackend.brutalInk
                    shadowOpacity: 1.0
                    shadowBlur: 0.0
                    shadowVerticalOffset: root.s(3)
                    shadowHorizontalOffset: root.s(3)
                }

                ColumnLayout {
                    id: coinListCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(4)
                    spacing: root.s(2)

                    Repeater {
                        model: root.cryptoCoins
                        delegate: Rectangle {
                            id: coinCard
                            required property var modelData
                            required property int index
                            readonly property bool up: modelData.change >= 0
                            readonly property color chCol: up ? root.colGreen : root.colRed
                            readonly property color symCol: modelData.symbol === "BTC" ? root.colGold : (modelData.symbol === "ETH" ? root.colBlue : ThemeBackend.mauve)

                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(44)
                            radius: root.s(10)
                            color: coinMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }

                            MouseArea { id: coinMa; anchors.fill: parent; hoverEnabled: true }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(8)
                                anchors.rightMargin: root.s(8)
                                spacing: root.s(9)

                                // Crisp Coin Badge
                                Rectangle {
                                    implicitWidth: root.s(40)
                                    implicitHeight: root.s(24)
                                    radius: root.s(7)
                                    color: root.isBrutal ? coinCard.symCol : Qt.alpha(coinCard.symCol, 0.16)
                                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                    border.color: ThemeBackend.brutalInk
                                    Text {
                                        anchors.centerIn: parent
                                        text: coinCard.modelData.symbol
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        font.bold: true
                                        color: root.isBrutal ? ThemeBackend.brutalInk : coinCard.symCol
                                    }
                                }

                                Text {
                                    text: coinCard.modelData.price > 0
                                        ? ("$" + coinCard.modelData.price.toLocaleString(Qt.locale("en_US"), "f", coinCard.modelData.price >= 100 ? 0 : 2))
                                        : "--"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12.5)
                                    font.bold: true
                                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                                }

                                Item { Layout.fillWidth: true }

                                // Smooth Sparkline
                                Canvas {
                                    width: root.s(58)
                                    height: root.s(22)
                                    property var pts: coinCard.modelData.spark || []
                                    property color lineCol: root.isBrutal ? (coinCard.up ? "#2e9e4f" : "#e0483e") : coinCard.chCol
                                    onPtsChanged: requestPaint()
                                    onPaint: {
                                        let ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        if (!pts || pts.length < 2) return;
                                        let mn = Math.min.apply(null, pts);
                                        let mx = Math.max.apply(null, pts);
                                        let span = (mx - mn) || 1;

                                        ctx.beginPath();
                                        for (let i = 0; i < pts.length; i++) {
                                            let x = (i / (pts.length - 1)) * width;
                                            let y = height - 3 - ((pts[i] - mn) / span) * (height - 6);
                                            if (i === 0) ctx.moveTo(x, y);
                                            else ctx.lineTo(x, y);
                                        }
                                        ctx.strokeStyle = lineCol.toString();
                                        ctx.lineWidth = 1.7;
                                        ctx.stroke();

                                        ctx.lineTo(width, height);
                                        ctx.lineTo(0, height);
                                        ctx.closePath();
                                        let grad = ctx.createLinearGradient(0, 0, 0, height);
                                        grad.addColorStop(0, Qt.alpha(lineCol, 0.25).toString());
                                        grad.addColorStop(1, Qt.alpha(lineCol, 0.0).toString());
                                        ctx.fillStyle = grad;
                                        ctx.fill();
                                    }
                                }

                                // Crisp Change Pill
                                Rectangle {
                                    implicitWidth: root.s(50)
                                    implicitHeight: root.s(22)
                                    radius: root.s(7)
                                    color: root.isBrutal ? coinCard.chCol : Qt.alpha(coinCard.chCol, 0.16)
                                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                    border.color: ThemeBackend.brutalInk
                                    Text {
                                        anchors.centerIn: parent
                                        text: (coinCard.up ? "+" : "-") + Math.abs(coinCard.modelData.change).toFixed(1) + "%"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        font.bold: true
                                        color: root.isBrutal ? ThemeBackend.brutalInk : coinCard.chCol
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // 4. WORLD CLOCK (2×2 SLEEK TILES)
        // ══════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showWorldClock
            spacing: root.s(6)

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.s(2)
                spacing: root.s(6)
                Text { text: "󰥔"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11.5); color: root.colBlue }
                Text {
                    text: "WORLD CLOCK"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    font.bold: true
                    font.letterSpacing: 1.0
                    color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: root.s(8)
                rowSpacing: root.s(8)

                Repeater {
                    model: root.worldCities
                    delegate: Rectangle {
                        required property var modelData
                        readonly property var ct: root.cityTimeObj(Number(modelData.offset) || 0)

                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(70)
                        radius: root.s(13)
                        color: root.isBrutal
                            ? (modelData.local ? ThemeBackend.brutalYellow : "#ffffff")
                            : (modelData.local
                                ? Qt.alpha(ThemeBackend.mauve, ThemeBackend.liquidGlass ? 0.18 : 0.16)
                                : root.surfaceFill(1))
                        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : (modelData.local ? 1 : 0)
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.45)
                        layer.enabled: root.isBrutal && root.visible
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: ThemeBackend.brutalInk
                            shadowOpacity: 1.0
                            shadowBlur: 0.0
                            shadowVerticalOffset: root.s(2)
                            shadowHorizontalOffset: root.s(2)
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(10)
                            spacing: root.s(2)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: root.s(5)

                                Text {
                                    text: ct.isNight ? "󰖔" : "󰖙"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: ct.isNight ? root.colBlue : root.colGold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10.5)
                                    font.bold: true
                                    color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    visible: !!modelData.local
                                    implicitWidth: locTxt.implicitWidth + root.s(8)
                                    implicitHeight: root.s(15)
                                    radius: root.s(5)
                                    color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                    border.color: ThemeBackend.brutalInk
                                    Text {
                                        id: locTxt
                                        anchors.centerIn: parent
                                        text: "LOCAL"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(7)
                                        font.bold: true
                                        color: root.isBrutal ? "#ffffff" : ThemeBackend.crust
                                    }
                                }
                            }

                            Text {
                                text: ct.time
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(18)
                                font.bold: true
                                color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ct.sub
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(8.5)
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // 5. WALLPAPERS STRIP (CLEAN, NO DOUBLE BOX)
        // ══════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showWallpapers
            spacing: root.s(7)

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.s(2)
                Layout.rightMargin: root.s(2)
                spacing: root.s(6)

                Text { text: "󰸉"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11.5); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                Text {
                    text: "WALLPAPERS"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    font.bold: true
                    font.letterSpacing: 1.0
                    color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                }
                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: shufRow.implicitWidth + root.s(12)
                    implicitHeight: root.s(22)
                    radius: root.s(11)
                    color: root.isBrutal ? (shufMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (shufMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : root.surfaceFill(1))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    RowLayout {
                        id: shufRow; anchors.centerIn: parent; spacing: root.s(4)
                        Text { text: "󰒝"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalInk : (shufMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext1) }
                        Text { text: "Shuffle"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: true; color: root.isBrutal ? ThemeBackend.brutalInk : (shufMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext1) }
                    }
                    MouseArea {
                        id: shufMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (typeof Wallpaper !== "undefined") Wallpaper.shuffle("", "fade"); }
                    }
                }

                Rectangle {
                    width: root.s(22); height: root.s(22); radius: root.s(11)
                    color: root.isBrutal ? (galMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff") : (galMa.containsMouse ? Qt.alpha(root.colBlue, 0.22) : root.surfaceFill(1))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Text {
                        anchors.centerIn: parent
                        text: "󰊓"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(10.5)
                        color: root.isBrutal ? ThemeBackend.brutalInk : (galMa.containsMouse ? root.colBlue : ThemeBackend.subtext1)
                    }
                    MouseArea {
                        id: galMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                            Quickshell.execDetached(["serpantinum", "msg", "toggle", "wallpaper"]);
                        }
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(76)
                contentWidth: wpRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: wpRow
                    height: parent.height
                    spacing: root.s(8)

                    Repeater {
                        model: root.wallpaperFiles
                        delegate: Rectangle {
                            required property string modelData
                            readonly property int sepIdx: modelData.indexOf("|")
                            readonly property string thumbPath: sepIdx >= 0 ? modelData.slice(0, sepIdx) : modelData
                            readonly property string origPath: sepIdx >= 0 ? modelData.slice(sepIdx + 1) : modelData

                            width: root.s(116)
                            height: root.s(74)
                            radius: root.s(11)
                            color: root.surfaceFill(1)
                            clip: true
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.8)) : (wpItemMa.containsMouse ? 2 : 0)
                            border.color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve

                            Image {
                                id: wpImg
                                anchors.fill: parent
                                source: "file://" + thumbPath
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 240
                                sourceSize.height: 150
                                scale: wpItemMa.containsMouse ? 1.07 : 1.0
                                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                                onStatusChanged: {
                                    if (status === Image.Error && source !== ("file://" + origPath)) {
                                        source = "file://" + origPath;
                                    }
                                }
                            }

                            MouseArea {
                                id: wpItemMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (typeof Wallpaper !== "undefined") Wallpaper.setWallpaper("all", origPath, "fade");
                                }
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // 6. QUICK NOTE (OPTIONAL)
        // ══════════════════════════════════════════════
        Rectangle {
            Layout.fillWidth: true
            visible: root.showQuickNote
            implicitHeight: root.s(106)
            radius: root.s(14)
            color: root.surfaceFill(1)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : (quickNoteEdit.activeFocus ? 1 : 0)
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.55)
            layer.enabled: root.isBrutal && root.visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text { text: "󰎞"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                    Text {
                        text: "QUICK NOTE"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        font.bold: true
                        font.letterSpacing: 1.0
                        color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: noteSaveTimer.running ? "Saving…" : "Saved"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8.5)
                        color: noteSaveTimer.running ? root.colGold : root.colGreen
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        id: quickNoteEdit
                        placeholderText: "Type a quick note…"
                        placeholderTextColor: ThemeBackend.overlay0
                        color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        selectionColor: Qt.alpha(ThemeBackend.mauve, 0.35)
                        selectedTextColor: ThemeBackend.text
                        wrapMode: TextArea.Wrap
                        padding: 0
                        background: null
                        onTextChanged: {
                            if (!root._syncingNote) noteSaveTimer.restart();
                        }
                    }
                }
            }

            Timer {
                id: noteSaveTimer
                interval: 600
                repeat: false
                onTriggered: {
                    if (typeof Config === "undefined") return;
                    let sObj = Object.assign({}, Config.getSetting("sidebar", {}));
                    sObj.quickNote = quickNoteEdit.text;
                    Config.setSetting("sidebar", sObj);
                }
            }
        }
    }
}