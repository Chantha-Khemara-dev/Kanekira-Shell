import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Flickable {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    contentWidth: width
    contentHeight: col.implicitHeight + s(8)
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
    property int weekOffset: 0

    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        onTriggered: root.now = new Date()
    }

    // Volume helper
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
        let dir = Config.getSetting("wallpaperDir", "") || Config.getSetting("wallpaper_dir", "") || Quickshell.env("WALLPAPER_DIR") || (Quickshell.env("HOME") + "/Pictures/Wallpapers");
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
        let utcMs = root.now.getTime() + (root.now.getTimezoneOffset() * 60000);
        let d = new Date(utcMs + offsetHours * 3600000);
        let hh = String(d.getHours()).padStart(2, "0");
        let mm = String(d.getMinutes()).padStart(2, "0");
        let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        let dd = String(d.getDate()).padStart(2, "0");
        let mo = String(d.getMonth() + 1).padStart(2, "0");
        let sign = offsetHours >= 0 ? "+" : "-";
        let absH = String(Math.abs(Math.trunc(offsetHours))).padStart(2, "0");
        return {
            time: hh + ":" + mm,
            sub: "GMT" + sign + absH + ":00 · " + days[d.getDay()] + " " + dd + "/" + mo,
            isNight: d.getHours() < 6 || d.getHours() >= 19
        };
    }

    // ── Week Strip Helper ──
    readonly property var weekDays: {
        let base = new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate());
        let dow = base.getDay(); // 0=Sun
        let sunday = new Date(base.getTime() - dow * 86400000 + root.weekOffset * 7 * 86400000);
        let labels = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];
        let res = [];
        for (let i = 0; i < 7; i++) {
            let d = new Date(sunday.getTime() + i * 86400000);
            res.push({
                label: labels[i],
                dayNum: d.getDate(),
                isToday: d.getFullYear() === root.now.getFullYear() && d.getMonth() === root.now.getMonth() && d.getDate() === root.now.getDate()
            });
        }
        return res;
    }

    Component.onCompleted: {
        if (showCrypto) fetchCrypto();
        if (showWallpapers) loadWallpapers();
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: root.s(14)

        // ── 1. Clock & Quick Actions Header ──
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showClockWeather
            spacing: root.s(4)

            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: root.s(2)
                    Text {
                        text: Qt.formatTime(root.now, "h:mm AP")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(34)
                        font.weight: Font.Light
                        color: ThemeBackend.text
                    }
                    Text {
                        text: Qt.formatDate(root.now, "ddd, dd/MM")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13)
                        color: ThemeBackend.subtext0
                    }
                }

                Item { Layout.fillWidth: true }

                RowLayout {
                    spacing: root.s(8)
                    Layout.alignment: Qt.AlignTop

                    // Volume chip
                    Rectangle {
                        implicitWidth: volRow.implicitWidth + root.s(14)
                        implicitHeight: root.s(28)
                        radius: root.s(14)
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)

                        RowLayout {
                            id: volRow
                            anchors.centerIn: parent
                            spacing: root.s(5)
                            Text {
                                text: root.volPct === 0 ? "󰖁" : (root.volPct < 50 ? "󰖀" : "󰕾")
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(13)
                                color: ThemeBackend.subtext1
                            }
                            Text {
                                text: root.volPct
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                color: ThemeBackend.text
                            }
                        }
                    }

                    // Settings shortcut button
                    Rectangle {
                        width: root.s(28)
                        height: root.s(28)
                        radius: root.s(14)
                        color: setMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)
                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(14)
                            color: ThemeBackend.subtext1
                        }
                        MouseArea {
                            id: setMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "settings"]);
                            }
                        }
                    }
                }
            }

            // ── Weather Summary ──
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: root.s(8)
                spacing: root.s(10)

                Text {
                    text: (typeof Weather !== "undefined" && Weather.currentIcon) ? Weather.currentIcon : "󰖐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(30)
                    color: (typeof Weather !== "undefined" && Weather.currentHex) ? Weather.currentHex : ThemeBackend.blue
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(2)

                    RowLayout {
                        spacing: root.s(8)
                        Text {
                            text: (typeof Weather !== "undefined" && Weather.currentTempFormatted) ? Weather.currentTempFormatted : "--°"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(20)
                            font.weight: Font.Medium
                            color: ThemeBackend.text
                        }
                        Text {
                            text: (typeof Weather !== "undefined" && Weather.data && Weather.data.desc) ? Weather.data.desc : "Weather"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        spacing: root.s(12)
                        readonly property var wd: (typeof Weather !== "undefined" && Weather.data) ? Weather.data : ({})
                        Text {
                            visible: parent.wd.humidity !== undefined
                            text: "󰖎 " + parent.wd.humidity + "%"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            color: ThemeBackend.subtext0
                        }
                        Text {
                            visible: parent.wd.wind !== undefined
                            text: "󰖝 " + parent.wd.wind
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            color: ThemeBackend.subtext0
                        }
                        Text {
                            visible: parent.wd.feels_like !== undefined
                            text: "󰔏 " + parent.wd.feels_like + "°"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            color: ThemeBackend.subtext0
                        }
                    }
                }

                Rectangle {
                    width: root.s(26)
                    height: root.s(26)
                    radius: root.s(13)
                    color: wRefMa.containsMouse ? ThemeBackend.surface1 : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                        color: ThemeBackend.subtext0
                    }
                    MouseArea {
                        id: wRefMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (typeof Weather !== "undefined" && typeof Weather.fetch === "function") Weather.fetch(true);
                        }
                    }
                }
            }
        }

        // ── 2. Week Calendar Strip ──
        RowLayout {
            Layout.fillWidth: true
            visible: root.showWeekStrip
            spacing: root.s(4)

            Rectangle {
                width: root.s(24); height: root.s(24); radius: root.s(12)
                color: prevWMa.containsMouse ? ThemeBackend.surface1 : "transparent"
                Text { anchors.centerIn: parent; text: "‹"; font.pixelSize: root.s(16); color: ThemeBackend.subtext0 }
                MouseArea { id: prevWMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.weekOffset-- }
            }

            Repeater {
                model: root.weekDays
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(46)
                    radius: root.s(10)
                    color: modelData.isToday ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.22) : "transparent"
                    border.width: modelData.isToday ? 1 : 0
                    border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.5)

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: root.s(2)
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            color: modelData.isToday ? ThemeBackend.mauve : ThemeBackend.subtext0
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: modelData.dayNum
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            font.weight: modelData.isToday ? Font.Bold : Font.Normal
                            color: modelData.isToday ? ThemeBackend.mauve : ThemeBackend.text
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (root.weekOffset !== 0) root.weekOffset = 0; }
                    }
                }
            }

            Rectangle {
                width: root.s(24); height: root.s(24); radius: root.s(12)
                color: nextWMa.containsMouse ? ThemeBackend.surface1 : "transparent"
                Text { anchors.centerIn: parent; text: "›"; font.pixelSize: root.s(16); color: ThemeBackend.subtext0 }
                MouseArea { id: nextWMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.weekOffset++ }
            }
        }

        // ── 3. Crypto Tracker ──
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showCrypto
            spacing: root.s(6)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰠓  Crypto"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.weight: Font.DemiBold
                    color: ThemeBackend.subtext1
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: root.cryptoLoading ? "…" : "󰑐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(13)
                    color: ThemeBackend.subtext0
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.fetchCrypto()
                    }
                }
            }

            Repeater {
                model: root.cryptoCoins
                delegate: RowLayout {
                    id: coinRow
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: root.s(8)

                    Text {
                        text: modelData.symbol
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                        Layout.preferredWidth: root.s(42)
                    }

                    Text {
                        text: modelData.price > 0 ? ("$" + modelData.price.toLocaleString(Qt.locale("en_US"), "f", modelData.price >= 100 ? 0 : 2)) : "--"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        color: ThemeBackend.subtext1
                    }

                    Item { Layout.fillWidth: true }

                    // Mini sparkline
                    Canvas {
                        width: root.s(54)
                        height: root.s(18)
                        property var pts: coinRow.modelData.spark || []
                        property bool up: coinRow.modelData.change >= 0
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
                                let y = height - 2 - ((pts[i] - mn) / span) * (height - 4);
                                if (i === 0) ctx.moveTo(x, y);
                                else ctx.lineTo(x, y);
                            }
                            ctx.strokeStyle = up ? ThemeBackend.green.toString() : ThemeBackend.red.toString();
                            ctx.lineWidth = 1.5;
                            ctx.stroke();
                        }
                    }

                    Text {
                        readonly property bool up: modelData.change >= 0
                        text: (up ? "▲ " : "▼ ") + Math.abs(modelData.change).toFixed(1) + "%"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        color: up ? ThemeBackend.green : ThemeBackend.red
                        Layout.preferredWidth: root.s(52)
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }

        // ── 4. World Clock ──
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showWorldClock
            spacing: root.s(6)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰥔  World Clock"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.weight: Font.DemiBold
                    color: ThemeBackend.subtext1
                }
                Item { Layout.fillWidth: true }
            }

            Repeater {
                model: root.worldCities
                delegate: Rectangle {
                    required property var modelData
                    readonly property var ct: root.cityTimeObj(Number(modelData.offset) || 0)
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(46)
                    radius: root.s(10)
                    color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                    border.width: modelData.local ? 1 : 0
                    border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(10)
                        anchors.rightMargin: root.s(12)
                        spacing: root.s(10)

                        Rectangle {
                            width: root.s(28); height: root.s(28); radius: root.s(14)
                            color: Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.8)
                            Text {
                                anchors.centerIn: parent
                                text: ct.isNight ? "󰖔" : "󰖙"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(14)
                                color: ct.isNight ? ThemeBackend.blue : ThemeBackend.yellow
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                font.weight: Font.DemiBold
                                color: ThemeBackend.text
                            }
                            Text {
                                text: ct.sub
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                color: ThemeBackend.subtext0
                            }
                        }

                        Rectangle {
                            visible: !!modelData.local
                            implicitWidth: locTxt.implicitWidth + root.s(10)
                            implicitHeight: root.s(18)
                            radius: root.s(4)
                            color: Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9)
                            Text {
                                id: locTxt
                                anchors.centerIn: parent
                                text: "LOCAL"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9)
                                font.weight: Font.Bold
                                color: ThemeBackend.subtext1
                            }
                        }

                        Text {
                            text: ct.time
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(14)
                            font.weight: Font.Medium
                            color: ThemeBackend.text
                        }
                    }
                }
            }
        }

        // ── 5. Quick Wallpapers Strip ──
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showWallpapers
            spacing: root.s(6)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "󰸉  Wallpapers"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.weight: Font.DemiBold
                    color: ThemeBackend.subtext1
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "󰒝"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: ThemeBackend.subtext0
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (typeof Wallpaper !== "undefined") Wallpaper.shuffle("", "fade"); }
                    }
                }
                Text {
                    text: "󰊓"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: ThemeBackend.subtext0
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SidebarLeftController.hide();
                            Quickshell.execDetached(["serpantinum", "msg", "toggle", "wallpaper"]);
                        }
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(68)
                contentWidth: wpRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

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
                            width: root.s(104)
                            height: root.s(66)
                            radius: root.s(8)
                            color: ThemeBackend.surface0
                            clip: true
                            border.width: wpItemMa.containsMouse ? 2 : 1
                            border.color: wpItemMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

                            Image {
                                id: wpImg
                                anchors.fill: parent
                                source: "file://" + thumbPath
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 220
                                sourceSize.height: 140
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

        // ── 6. Quick Note (optional, toggled in Settings) ──
        ColumnLayout {
            Layout.fillWidth: true
            visible: root.showQuickNote
            spacing: root.s(6)

            Text {
                text: "󰎞  Quick Note"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.DemiBold
                color: ThemeBackend.subtext1
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(86)
                radius: root.s(10)
                color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.6)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: root.s(8)
                    TextArea {
                        id: quickNoteEdit
                        text: root.cfg.quickNote || ""
                        placeholderText: "Type a quick note..."
                        placeholderTextColor: ThemeBackend.overlay0
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        wrapMode: TextArea.Wrap
                        background: null
                        onTextChanged: noteSaveTimer.restart()
                    }
                }
            }

            Timer {
                id: noteSaveTimer
                interval: 600
                repeat: false
                onTriggered: {
                    let sObj = Object.assign({}, Config.getSetting("sidebar", {}));
                    sObj.quickNote = quickNoteEdit.text;
                    Config.setSetting("sidebar", sObj);
                }
            }
        }
    }
}
