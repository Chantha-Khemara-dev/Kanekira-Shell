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

    readonly property var dayLabels: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    readonly property var modeTabs: [
        { id: "airing",   icon: "󰃰", label: "Airing" },
        { id: "trending", icon: "󰈸", label: "Trending" },
        { id: "top",      icon: "󰓎", label: "Top" }
    ]

    property string activeMode: "airing" // "airing" | "trending" | "top"
    property int selectedDay: (new Date().getDay() + 6) % 7
    property string searchQuery: ""

    property bool loading: false
    property bool loadingMore: false
    property bool hasMore: true
    property int currentPage: 1
    property string errorMessage: ""
    property string copiedMsg: ""
    property var airingCache: []
    property bool _suppressNextFinish: false

    // Selected anime for the in-tab details overlay
    property var detailItem: null

    ListModel {
        id: animeModel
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
        if (hovered) return Qt.alpha(accent || ThemeBackend.mauve, 0.58);
        return Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.12 : 0.07);
    }

    function scoreColor(sc) {
        if (sc >= 80) return ThemeBackend.green;
        if (sc >= 65) return ThemeBackend.yellow;
        if (sc > 0) return ThemeBackend.red;
        return ThemeBackend.subtext0;
    }

    function formatCountdown(secs) {
        if (!secs || secs <= 0) return "Airing soon";
        let d = Math.floor(secs / 86400);
        let h = Math.floor((secs % 86400) / 3600);
        let m = Math.floor((secs % 3600) / 60);
        if (d > 0) return "in " + d + "d " + h + "h";
        if (h > 0) return "in " + h + "h " + m + "m";
        return "in " + Math.max(1, m) + "m";
    }

    function cleanHtml(str) {
        if (!str) return "No synopsis available.";
        return String(str)
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]*>/g, "")
            .replace(/&quot;/g, "\"")
            .replace(/&#039;/g, "'")
            .replace(/&amp;/g, "&")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/\n{3,}/g, "\n\n")
            .trim();
    }

    function copyToClipboard(txt, label) {
        if (!txt) return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        root.copiedMsg = label || "Copied!";
        copiedTimer.restart();
    }

    function parseMediaItem(a) {
        let next = a.nextAiringEpisode;
        let airDay = -1;
        let epsText = a.episodes ? (a.episodes + " eps") : "Ongoing";
        let countdown = "";

        if (next && next.airingAt) {
            let d = new Date(next.airingAt * 1000);
            airDay = (d.getDay() + 6) % 7;
            epsText = "Ep " + (next.episode || "?");
            countdown = formatCountdown(next.timeUntilAiring);
        }

        let studio = "";
        if (a.studios && Array.isArray(a.studios.nodes) && a.studios.nodes.length > 0) {
            studio = a.studios.nodes[0].name || "";
        }

        let genreStr = Array.isArray(a.genres) ? a.genres.slice(0, 3).join("|") : "";

        return {
            title: String((a.title && (a.title.userPreferred || a.title.english || a.title.romaji)) || "Untitled"),
            subtitle: String((a.title && a.title.romaji && a.title.english && a.title.romaji !== a.title.english) ? a.title.romaji : ""),
            score: Number(a.averageScore || 0),
            eps: String(epsText),
            countdown: String(countdown),
            format: String(a.format || "TV").replace("_", " "),
            year: Number(a.seasonYear || 0),
            studio: String(studio),
            genres: String(genreStr),
            desc: String(cleanHtml(a.description)),
            cover: String((a.coverImage && (a.coverImage.extraLarge || a.coverImage.large || a.coverImage.medium)) || ""),
            banner: String(a.bannerImage || (a.coverImage && (a.coverImage.extraLarge || a.coverImage.large)) || ""),
            accent: String((a.coverImage && a.coverImage.color) || ""),
            url: String(a.siteUrl || ""),
            airDay: Number(airDay),
            airingAt: Number(next && next.airingAt ? next.airingAt : 0)
        };
    }

    function applyAiringDayFilter() {
        animeModel.clear();
        let dayItems = root.airingCache.filter(it => it.airDay === root.selectedDay);
        dayItems.sort((a, b) => a.airingAt - b.airingAt);
        for (let i = 0; i < dayItems.length; i++) {
            animeModel.append(dayItems[i]);
        }
        root.errorMessage = dayItems.length === 0
            ? ("No shows scheduled for " + root.dayLabels[root.selectedDay])
            : "";
        animeList.contentY = 0;
    }

    function fetchAnime(append) {
        let search = root.searchQuery.trim();
        let isAiringMode = (search === "" && root.activeMode === "airing");

        if (append) {
            if (isAiringMode || root.loading || root.loadingMore || !root.hasMore) return;
            root.loadingMore = true;
        } else {
            if (animeProc.running) {
                root._suppressNextFinish = true;
                animeProc.running = false;
            }
            root.currentPage = 1;
            root.hasMore = !isAiringMode;
            root.errorMessage = "";
            root.loadingMore = false;
            root.loading = true;
            animeModel.clear();
            animeList.contentY = 0;
        }

        let fields = "title { romaji english userPreferred } averageScore episodes format seasonYear genres description(asHtml: false) bannerImage coverImage { extraLarge large medium color } siteUrl studios(isMain: true) { nodes { name } } nextAiringEpisode { airingAt episode timeUntilAiring }";
        let query = "";
        let variables = {};

        if (search !== "") {
            query = "query ($p: Int, $s: String) { Page(page: $p, perPage: 20) { pageInfo { hasNextPage } media(search: $s, type: ANIME, sort: POPULARITY_DESC) { " + fields + " } } }";
            variables = { p: root.currentPage, s: search };
        } else if (root.activeMode === "airing") {
            query = "query { Page(page: 1, perPage: 50) { pageInfo { hasNextPage } media(type: ANIME, status: RELEASING, sort: POPULARITY_DESC) { " + fields + " } } }";
            variables = {};
        } else if (root.activeMode === "trending") {
            query = "query ($p: Int) { Page(page: $p, perPage: 20) { pageInfo { hasNextPage } media(type: ANIME, sort: TRENDING_DESC) { " + fields + " } } }";
            variables = { p: root.currentPage };
        } else {
            query = "query ($p: Int) { Page(page: $p, perPage: 20) { pageInfo { hasNextPage } media(type: ANIME, sort: SCORE_DESC) { " + fields + " } } }";
            variables = { p: root.currentPage };
        }

        let body = JSON.stringify({ query: query, variables: variables });
        animeProc.command = [
            "curl", "-fsSL", "--max-time", "15", "-X", "POST",
            "-H", "Content-Type: application/json",
            "-H", "Accept: application/json",
            "--data", body,
            "https://graphql.anilist.co"
        ];
        animeProc.running = true;
        loadTimeout.restart();
    }

    function selectMode(modeId) {
        if (root.activeMode === modeId && root.searchQuery.trim() === "" && animeModel.count > 0) return;
        root.activeMode = modeId;
        root.searchQuery = "";
        searchIn.text = "";
        if (modeId === "airing" && root.airingCache.length > 0) {
            root.hasMore = false;
            root.loading = false;
            root.applyAiringDayFilter();
        } else {
            root.fetchAnime(false);
        }
    }

    Process {
        id: animeProc
        stdout: StdioCollector {
            onStreamFinished: {
                loadTimeout.stop();
                if (root._suppressNextFinish) {
                    root._suppressNextFinish = false;
                    return;
                }

                let wasAppend = root.loadingMore;
                root.loading = false;
                root.loadingMore = false;

                try {
                    let obj = JSON.parse(text);
                    let page = obj && obj.data && obj.data.Page;
                    let media = page && page.media;
                    if (Array.isArray(media)) {
                        let parsed = media.map(a => root.parseMediaItem(a));
                        let isAiringMode = (root.searchQuery.trim() === "" && root.activeMode === "airing");

                        if (isAiringMode) {
                            root.airingCache = parsed;
                            root.hasMore = false;
                            root.applyAiringDayFilter();
                            return;
                        }

                        for (let i = 0; i < parsed.length; i++) {
                            animeModel.append(parsed[i]);
                        }
                        root.hasMore = Boolean(page.pageInfo && page.pageInfo.hasNextPage) && parsed.length > 0;
                        root.currentPage++;
                        if (!wasAppend && animeModel.count === 0) {
                            root.errorMessage = "No anime found";
                        }
                        return;
                    }
                } catch (e) {}

                if (!wasAppend) root.errorMessage = "Could not reach AniList";
            }
        }
    }

    Timer {
        id: loadTimeout
        interval: 18000
        onTriggered: {
            if (animeProc.running) animeProc.running = false;
            if (root.loading || root.loadingMore) {
                root.loading = false;
                root.loadingMore = false;
                if (animeModel.count === 0) root.errorMessage = "Network timeout — tap Retry";
            }
        }
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copiedMsg = ""
    }

    Component.onCompleted: fetchAnime(false)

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
                    text: "󰃀"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15)
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "Anime Hub"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    text: root.copiedMsg !== ""
                        ? ("✓ " + root.copiedMsg)
                        : (root.loading ? "Syncing with AniList…" : (animeModel.count + " titles · click for details"))
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: root.copiedMsg !== "" ? ThemeBackend.green : ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Refresh button
            Rectangle {
                Layout.preferredWidth: root.s(28)
                Layout.preferredHeight: root.s(28)
                radius: root.s(9)
                color: refMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : root.cardBg(false, false)
                border.width: 1
                border.color: root.cardBorder(refMa.containsMouse, ThemeBackend.mauve)
                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(13)
                    color: (refMa.containsMouse || root.loading) ? ThemeBackend.mauve : ThemeBackend.subtext0
                    RotationAnimator on rotation {
                        from: 0; to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: root.loading || root.loadingMore
                    }
                }
                MouseArea {
                    id: refMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activeMode === "airing") root.airingCache = [];
                        root.fetchAnime(false);
                    }
                }
            }
        }

        // ── 2. Search Bar ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(36)
            radius: root.s(11)
            color: root.cardBg(searchIn.activeFocus, false)
            border.width: 1
            border.color: root.cardBorder(searchIn.activeFocus || root.searchQuery !== "", ThemeBackend.mauve)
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
                    color: searchIn.activeFocus ? ThemeBackend.mauve : ThemeBackend.subtext0
                }

                TextInput {
                    id: searchIn
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    verticalAlignment: TextInput.AlignVCenter
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11.5)
                    clip: true
                    selectByMouse: true
                    onAccepted: {
                        root.searchQuery = text.trim();
                        root.fetchAnime(false);
                    }
                    onTextChanged: {
                        if (text.trim() === "" && root.searchQuery !== "") {
                            root.searchQuery = "";
                            if (root.activeMode === "airing" && root.airingCache.length > 0) {
                                root.applyAiringDayFilter();
                            } else {
                                root.fetchAnime(false);
                            }
                        }
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: parent.text === ""
                        text: "Search anime on AniList… press Enter"
                        color: ThemeBackend.overlay0
                        font: parent.font
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    visible: searchIn.text.length > 0
                    Layout.preferredWidth: root.s(22)
                    Layout.preferredHeight: root.s(22)
                    radius: root.s(6)
                    color: clrMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                    Text {
                        anchors.centerIn: parent
                        text: "󰅖"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(10)
                        color: clrMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0
                    }
                    MouseArea {
                        id: clrMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { searchIn.text = ""; searchIn.forceActiveFocus(); }
                    }
                }
            }
        }

        // ── 3. Mode Switcher (Airing / Trending / Top) ──
        Rectangle {
            visible: root.searchQuery.trim() === ""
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
                    model: root.modeTabs
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: root.activeMode === modelData.id

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(7)
                        color: selected
                            ? Qt.alpha(ThemeBackend.mauve, 0.24)
                            : (mMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: root.s(5)
                            Text {
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(11)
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
                            id: mMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectMode(modelData.id)
                        }
                    }
                }
            }
        }

        // ── 4. Weekday Pills (Airing Schedule) ──
        RowLayout {
            visible: root.searchQuery.trim() === "" && root.activeMode === "airing"
            Layout.fillWidth: true
            spacing: root.s(4)

            Repeater {
                model: root.dayLabels
                delegate: Rectangle {
                    required property int index
                    required property string modelData
                    readonly property bool act: root.selectedDay === index
                    readonly property bool isToday: ((new Date().getDay() + 6) % 7) === index

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(26)
                    radius: root.s(8)
                    color: act
                        ? ThemeBackend.mauve
                        : (dayMa.containsMouse ? root.cardBg(true, true) : root.cardBg(false, false))
                    border.width: 1
                    border.color: act
                        ? ThemeBackend.mauve
                        : (isToday ? Qt.alpha(ThemeBackend.mauve, 0.5) : Qt.rgba(1, 1, 1, 0.06))
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9.5)
                        font.bold: act || isToday
                        color: act ? ThemeBackend.crust : (isToday ? ThemeBackend.mauve : ThemeBackend.subtext1)
                    }

                    MouseArea {
                        id: dayMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedDay = index;
                            if (root.airingCache.length > 0) root.applyAiringDayFilter();
                            else root.fetchAnime(false);
                        }
                    }
                }
            }
        }

        // ── 5. Anime List (Hero #1 + Rich Cards + Infinite Scroll) ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: animeList
                anchors.fill: parent
                clip: true
                spacing: root.s(8)
                model: animeModel
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: root.s(420)

                onContentYChanged: {
                    if (!root.loading && !root.loadingMore && root.hasMore && animeModel.count > 0) {
                        if (contentHeight > height && (contentY + height >= contentHeight - root.s(260))) {
                            root.fetchAnime(true);
                        }
                    }
                }

                footer: Item {
                    width: animeList.width
                    height: (animeModel.count > 0 && root.hasMore) ? root.s(38) : 0
                    visible: animeModel.count > 0 && root.hasMore

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: root.s(6)
                        Text {
                            visible: root.loadingMore
                            text: "󰑐"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(12)
                            color: ThemeBackend.mauve
                            RotationAnimator on rotation {
                                from: 0; to: 360
                                duration: 800
                                loops: Animation.Infinite
                                running: root.loadingMore
                            }
                        }
                        Text {
                            text: root.loadingMore ? "Loading more anime…" : "Load more"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            color: root.loadingMore ? ThemeBackend.mauve : ThemeBackend.subtext0
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.loadingMore && root.hasMore
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.fetchAnime(true)
                    }
                }

                // Empty / Loading / Error state
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.loading || animeModel.count === 0
                    spacing: root.s(8)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loading ? "󰃀" : "󰈈"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(26)
                        color: ThemeBackend.subtext0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loading ? "Loading anime…" : (root.errorMessage || "No results")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11.5)
                        color: ThemeBackend.subtext0
                    }
                    Rectangle {
                        visible: !root.loading && root.errorMessage !== ""
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: retryTxt.implicitWidth + root.s(18)
                        implicitHeight: root.s(26)
                        radius: root.s(8)
                        color: Qt.alpha(ThemeBackend.mauve, 0.22)
                        border.width: 1
                        border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
                        Text {
                            id: retryTxt
                            anchors.centerIn: parent
                            text: "Retry"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10.5)
                            font.bold: true
                            color: ThemeBackend.mauve
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.fetchAnime(false)
                        }
                    }
                }

                delegate: Item {
                    id: del
                    required property int index
                    required property string title
                    required property string subtitle
                    required property int score
                    required property string eps
                    required property string countdown
                    required property string format
                    required property int year
                    required property string studio
                    required property string genres
                    required property string desc
                    required property string cover
                    required property string banner
                    required property string accent
                    required property string url

                    readonly property bool isHero: index === 0 && banner !== ""
                    readonly property var genreList: genres !== "" ? genres.split("|") : []

                    function openDetails() {
                        root.detailItem = {
                            title: del.title,
                            subtitle: del.subtitle,
                            score: del.score,
                            eps: del.eps,
                            countdown: del.countdown,
                            format: del.format,
                            year: del.year,
                            studio: del.studio,
                            genres: del.genreList,
                            desc: del.desc,
                            cover: del.cover,
                            banner: del.banner,
                            url: del.url
                        };
                    }

                    width: ListView.view.width
                    height: isHero ? heroCard.implicitHeight : rowCard.implicitHeight

                    // ── A. Featured Spotlight Hero Card (#1) ──
                    Rectangle {
                        id: heroCard
                        visible: del.isHero
                        width: parent.width
                        implicitHeight: root.s(146)
                        radius: root.s(13)
                        color: root.cardBg(true, heroMa.containsMouse)
                        border.width: 1
                        border.color: root.cardBorder(heroMa.containsMouse, ThemeBackend.mauve)
                        clip: true
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        // Background Banner
                        Image {
                            anchors.fill: parent
                            source: del.isHero ? del.banner : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 560
                            sourceSize.height: 260
                            opacity: 0.72
                        }

                        // Dark gradient scrim for text legibility
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.25) }
                                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.65) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.90) }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(10)
                            spacing: root.s(10)

                            // Poster inset
                            Rectangle {
                                Layout.preferredWidth: root.s(76)
                                Layout.preferredHeight: root.s(112)
                                Layout.alignment: Qt.AlignVCenter
                                radius: root.s(9)
                                color: ThemeBackend.crust
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.22)
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: del.isHero ? del.cover : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize.width: 180
                                    sourceSize.height: 260
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: root.s(5)

                                // Top Badges
                                RowLayout {
                                    spacing: root.s(5)

                                    Rectangle {
                                        implicitWidth: heroTag.implicitWidth + root.s(10)
                                        implicitHeight: root.s(18)
                                        radius: root.s(5)
                                        color: ThemeBackend.mauve
                                        Text {
                                            id: heroTag
                                            anchors.centerIn: parent
                                            text: root.searchQuery !== "" ? "TOP MATCH"
                                                : (root.activeMode === "airing" ? "NEXT AIRING"
                                                : (root.activeMode === "trending" ? "#1 TRENDING" : "#1 RATED"))
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(7.5)
                                            font.bold: true
                                            color: ThemeBackend.crust
                                        }
                                    }

                                    Rectangle {
                                        visible: del.score > 0
                                        implicitWidth: heroSc.implicitWidth + root.s(10)
                                        implicitHeight: root.s(18)
                                        radius: root.s(5)
                                        color: Qt.rgba(0, 0, 0, 0.6)
                                        border.width: 1
                                        border.color: Qt.alpha(root.scoreColor(del.score), 0.65)
                                        Text {
                                            id: heroSc
                                            anchors.centerIn: parent
                                            text: "★ " + del.score + "%"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(8)
                                            font.bold: true
                                            color: root.scoreColor(del.score)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: del.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12.5)
                                    font.bold: true
                                    color: "#ffffff"
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (del.studio !== "" ? (del.studio + " · ") : "")
                                        + del.eps + (del.countdown !== "" ? (" · " + del.countdown) : "")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9.5)
                                    color: Qt.rgba(1, 1, 1, 0.78)
                                    elide: Text.ElideRight
                                }

                                Item { Layout.fillHeight: true }

                                // Genre chips
                                RowLayout {
                                    spacing: root.s(4)
                                    Repeater {
                                        model: del.genreList.slice(0, 2)
                                        delegate: Rectangle {
                                            required property string modelData
                                            implicitWidth: gTxt.implicitWidth + root.s(10)
                                            implicitHeight: root.s(17)
                                            radius: root.s(5)
                                            color: Qt.rgba(1, 1, 1, 0.14)
                                            Text {
                                                id: gTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: root.s(8)
                                                color: "#ffffff"
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: heroMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) root.copyToClipboard(del.url, "Link copied");
                                else del.openDetails();
                            }
                        }
                    }

                    // ── B. Standard Rich Anime Card ──
                    Rectangle {
                        id: rowCard
                        visible: !del.isHero
                        width: parent.width
                        implicitHeight: root.s(92)
                        radius: root.s(11)
                        color: root.cardBg(false, anMa.containsMouse)
                        border.width: 1
                        border.color: root.cardBorder(anMa.containsMouse, ThemeBackend.mauve)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(7)
                            spacing: root.s(10)

                            // Poster with Score Overlay
                            Rectangle {
                                Layout.preferredWidth: root.s(56)
                                Layout.preferredHeight: root.s(78)
                                Layout.alignment: Qt.AlignVCenter
                                radius: root.s(8)
                                color: Qt.alpha(ThemeBackend.crust, 0.7)
                                border.width: 1
                                border.color: del.accent !== "" ? Qt.alpha(del.accent, 0.45) : Qt.rgba(1, 1, 1, 0.08)
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: posterImg.status !== Image.Ready
                                    text: "󰃀"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(16)
                                    color: ThemeBackend.overlay0
                                }

                                Image {
                                    id: posterImg
                                    anchors.fill: parent
                                    source: !del.isHero ? del.cover : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize.width: 140
                                    sourceSize.height: 200
                                }

                                // Score badge bottom-left of poster
                                Rectangle {
                                    visible: del.score > 0
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.margins: root.s(3)
                                    implicitWidth: scTxt.implicitWidth + root.s(7)
                                    implicitHeight: root.s(14)
                                    radius: root.s(4)
                                    color: Qt.rgba(0, 0, 0, 0.78)
                                    Text {
                                        id: scTxt
                                        anchors.centerIn: parent
                                        text: "★" + del.score
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(7.5)
                                        font.bold: true
                                        color: root.scoreColor(del.score)
                                    }
                                }
                            }

                            // Info column
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: root.s(3)

                                // Title
                                Text {
                                    Layout.fillWidth: true
                                    text: del.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11.5)
                                    font.bold: true
                                    color: ThemeBackend.text
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                // Meta line: Format · Episodes · Countdown
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(5)

                                    Rectangle {
                                        implicitWidth: fmtTxt.implicitWidth + root.s(8)
                                        implicitHeight: root.s(15)
                                        radius: root.s(4)
                                        color: Qt.alpha(ThemeBackend.blue, 0.16)
                                        Text {
                                            id: fmtTxt
                                            anchors.centerIn: parent
                                            text: del.format
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(7.5)
                                            font.bold: true
                                            color: ThemeBackend.blue
                                        }
                                    }

                                    Text {
                                        text: del.eps
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        font.bold: del.countdown !== ""
                                        color: del.countdown !== "" ? ThemeBackend.mauve : ThemeBackend.subtext0
                                    }

                                    Text {
                                        visible: del.countdown !== ""
                                        Layout.fillWidth: true
                                        text: "· " + del.countdown
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9)
                                        color: ThemeBackend.yellow
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: del.countdown === "" && del.year > 0
                                        text: "· " + del.year
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9)
                                        color: ThemeBackend.overlay0
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // Bottom Genres & Studio
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(4)

                                    Repeater {
                                        model: del.genreList.slice(0, 2)
                                        delegate: Rectangle {
                                            required property string modelData
                                            implicitWidth: rgTxt.implicitWidth + root.s(8)
                                            implicitHeight: root.s(15)
                                            radius: root.s(4)
                                            color: Qt.rgba(1, 1, 1, 0.06)
                                            Text {
                                                id: rgTxt
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: root.s(7.5)
                                                color: ThemeBackend.subtext1
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: anMa.containsMouse
                                        text: "󰅂"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(13)
                                        color: ThemeBackend.mauve
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: anMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) root.copyToClipboard(del.url, "Link copied");
                                else del.openDetails();
                            }
                        }
                    }
                }
            }

            // Floating Back-to-Top button
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: root.s(10)
                width: root.s(32)
                height: root.s(32)
                radius: root.s(16)
                visible: opacity > 0.01
                opacity: animeList.contentY > root.s(360) ? 1.0 : 0.0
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
                    onClicked: animeList.positionViewAtBeginning()
                }
            }
        }
    }

    // ── 6. In-Tab Anime Details Overlay ──
    Rectangle {
        id: detailOverlay
        anchors.fill: parent
        z: 100
        visible: opacity > 0.01
        opacity: root.detailItem !== null ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        color: Qt.alpha(ThemeBackend.crust, 0.72)
        radius: root.s(12)

        MouseArea {
            anchors.fill: parent
            onClicked: root.detailItem = null
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: root.s(6)
            radius: root.s(13)
            color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.mantle, 0.96) : ThemeBackend.mantle
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.mauve, 0.45)
            clip: true

            MouseArea { anchors.fill: parent } // swallow clicks inside sheet

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Top Banner + Close Button
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(132)
                    clip: true

                    Image {
                        anchors.fill: parent
                        source: root.detailItem ? root.detailItem.banner : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.25) }
                            GradientStop { position: 1.0; color: ThemeBackend.mantle }
                        }
                    }

                    // Close button
                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: root.s(8)
                        width: root.s(26); height: root.s(26); radius: root.s(8)
                        color: closeDetMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.85) : Qt.rgba(0, 0, 0, 0.6)
                        Text { anchors.centerIn: parent; text: "󰅖"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: "#ffffff" }
                        MouseArea {
                            id: closeDetMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.detailItem = null
                        }
                    }

                    // Poster + Title Header
                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: root.s(10)
                        spacing: root.s(10)

                        Rectangle {
                            Layout.preferredWidth: root.s(64)
                            Layout.preferredHeight: root.s(92)
                            radius: root.s(8)
                            color: ThemeBackend.crust
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.22)
                            clip: true
                            Image {
                                anchors.fill: parent
                                source: root.detailItem ? root.detailItem.cover : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignBottom
                            spacing: root.s(3)

                            Text {
                                Layout.fillWidth: true
                                text: root.detailItem ? root.detailItem.title : ""
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(13)
                                font.bold: true
                                color: ThemeBackend.text
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                visible: root.detailItem && root.detailItem.studio !== ""
                                text: root.detailItem ? root.detailItem.studio : ""
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9.5)
                                color: ThemeBackend.mauve
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: root.s(6)
                                Text {
                                    visible: root.detailItem && root.detailItem.score > 0
                                    text: root.detailItem ? ("★ " + root.detailItem.score + "%") : ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10)
                                    font.bold: true
                                    color: root.detailItem ? root.scoreColor(root.detailItem.score) : ThemeBackend.subtext0
                                }
                                Text {
                                    text: root.detailItem ? (root.detailItem.format + " · " + root.detailItem.eps) : ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9.5)
                                    color: ThemeBackend.subtext1
                                }
                            }
                        }
                    }
                }

                // Genres + Scrollable Synopsis
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: root.s(10)
                    spacing: root.s(8)

                    Flow {
                        Layout.fillWidth: true
                        spacing: root.s(5)
                        Repeater {
                            model: root.detailItem ? root.detailItem.genres : []
                            delegate: Rectangle {
                                required property string modelData
                                implicitWidth: dgTxt.implicitWidth + root.s(12)
                                implicitHeight: root.s(20)
                                radius: root.s(6)
                                color: Qt.alpha(ThemeBackend.mauve, 0.16)
                                border.width: 1
                                border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
                                Text {
                                    id: dgTxt
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8.5)
                                    font.bold: true
                                    color: ThemeBackend.mauve
                                }
                            }
                        }
                    }

                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        TextArea {
                            readOnly: true
                            text: root.detailItem ? root.detailItem.desc : ""
                            color: ThemeBackend.subtext1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            wrapMode: TextArea.Wrap
                            padding: 0
                            background: null
                        }
                    }

                    // Bottom Action Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.s(6)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(32)
                            radius: root.s(9)
                            color: openAnMa.containsMouse ? Qt.lighter(ThemeBackend.mauve, 1.08) : ThemeBackend.mauve
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: root.s(6)
                                Text { text: "󰏌"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: ThemeBackend.crust }
                                Text { text: "Open AniList"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10.5); font.bold: true; color: ThemeBackend.crust }
                            }
                            MouseArea {
                                id: openAnMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.detailItem && root.detailItem.url)
                                        Quickshell.execDetached(["xdg-open", root.detailItem.url]);
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: root.s(86)
                            Layout.preferredHeight: root.s(32)
                            radius: root.s(9)
                            color: cpDetMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.9) : root.cardBg(false, false)
                            border.width: 1
                            border.color: root.cardBorder(cpDetMa.containsMouse, ThemeBackend.mauve)
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: root.s(5)
                                Text { text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.text }
                                Text { text: "Copy"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10); font.bold: true; color: ThemeBackend.text }
                            }
                            MouseArea {
                                id: cpDetMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.detailItem)
                                        root.copyToClipboard(root.detailItem.title, "Title copied");
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}