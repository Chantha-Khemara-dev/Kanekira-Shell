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

    readonly property var feeds: [
        { id: "devto", label: "Dev.to",      icon: "󰌠" },
        { id: "space", label: "Sci & Space", icon: "󰑣" },
        { id: "hn",    label: "Hacker News", icon: "" }
    ]

    property string activeFeed: "devto"
    property bool loading: false
    property bool loadingMore: false
    property bool hasError: false
    property bool hasMore: true
    property int currentPage: 0
    property string copiedUrl: ""
    property var seenUrls: ({})
    property bool _suppressNextFinish: false

    ListModel {
        id: storiesModel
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

    function extractHost(url) {
        if (!url) return "";
        let m = String(url).match(/^https?:\/\/(?:www\.)?([^\/?#]+)/i);
        return m ? m[1] : "";
    }

    function timeAgo(isoStr) {
        if (!isoStr) return "";
        let ts = Date.parse(isoStr);
        if (isNaN(ts)) return "";
        let diff = Math.max(0, Math.floor((Date.now() - ts) / 1000));
        if (diff < 60) return "now";
        if (diff < 3600) return Math.floor(diff / 60) + "m ago";
        if (diff < 86400) return Math.floor(diff / 3600) + "h ago";
        return Math.floor(diff / 86400) + "d ago";
    }

    function buildUrl(feedId, pageNum) {
        if (feedId === "devto") {
            return "https://dev.to/api/articles?per_page=20&page=" + (pageNum + 1);
        }
        if (feedId === "space") {
            return "https://api.spaceflightnewsapi.net/v4/articles/?limit=20&offset=" + (pageNum * 20);
        }
        // Hacker News: page 0 = front page, page >= 1 = endless popular recent stories
        if (pageNum === 0) {
            return "https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=20";
        }
        return "https://hn.algolia.com/api/v1/search_by_date?tags=story&numericFilters=points%3E15&hitsPerPage=20&page=" + (pageNum - 1);
    }

    function fetchNews(append) {
        if (append) {
            if (root.loading || root.loadingMore || !root.hasMore) return;
            root.loadingMore = true;
        } else {
            if (newsProc.running) {
                root._suppressNextFinish = true;
                newsProc.running = false;
            }
            root.currentPage = 0;
            root.hasMore = true;
            root.hasError = false;
            root.loadingMore = false;
            root.loading = true;
            root.seenUrls = ({});
            storiesModel.clear();
            newsList.contentY = 0;
        }

        let url = buildUrl(root.activeFeed, root.currentPage);
        newsProc.command = ["curl", "-fsSL", "--max-time", "12", "-A", "Serpantinum-Quickshell/1.0", url];
        newsProc.running = true;
    }

    function selectFeed(feedId) {
        if (root.activeFeed === feedId && storiesModel.count > 0) return;
        root.activeFeed = feedId;
        root.fetchNews(false);
    }

    function copyLink(url) {
        if (!url) return;
        Quickshell.execDetached(["wl-copy", "--", url]);
        root.copiedUrl = url;
        copiedTimer.restart();
    }

    function appendUnique(items) {
        let added = 0;
        for (let i = 0; i < items.length; i++) {
            let it = items[i];
            let key = it.url || it.title;
            if (!key || root.seenUrls[key]) continue;
            root.seenUrls[key] = true;
            storiesModel.append(it);
            added++;
        }
        return added;
    }

    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copiedUrl = ""
    }

    Process {
        id: newsProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (root._suppressNextFinish) {
                    root._suppressNextFinish = false;
                    return;
                }
                let wasAppend = root.loadingMore;
                root.loading = false;
                root.loadingMore = false;

                let raw = text.trim();
                if (raw === "") {
                    if (!wasAppend) root.hasError = true;
                    return;
                }

                try {
                    let data = JSON.parse(raw);
                    let parsed = [];

                    if (root.activeFeed === "devto" && Array.isArray(data)) {
                        parsed = data.map(a => ({
                            title: String(a.title || ""),
                            image: String(a.cover_image || a.social_image || ""),
                            isIcon: false,
                            points: Number(a.positive_reactions_count || 0),
                            comments: Number(a.comments_count || 0),
                            author: String((a.user && a.user.name) ? a.user.name : "dev.to"),
                            tag: String((Array.isArray(a.tag_list) && a.tag_list.length > 0) ? ("#" + a.tag_list[0]) : "dev.to"),
                            time: String(root.timeAgo(a.published_timestamp || a.published_at)),
                            url: String(a.url || ""),
                            discussUrl: ""
                        }));
                    } else if (root.activeFeed === "space" && data && Array.isArray(data.results)) {
                        parsed = data.results.map(a => ({
                            title: String(a.title || ""),
                            image: String(a.image_url || ""),
                            isIcon: false,
                            points: -1,
                            comments: -1,
                            author: String(a.news_site || root.extractHost(a.url)),
                            tag: String(a.news_site || "Science"),
                            time: String(root.timeAgo(a.published_at)),
                            url: String(a.url || ""),
                            discussUrl: ""
                        }));
                    } else if (root.activeFeed === "hn" && data && Array.isArray(data.hits)) {
                        parsed = data.hits.map(h => {
                            let targetUrl = h.url || ("https://news.ycombinator.com/item?id=" + h.objectID);
                            let host = root.extractHost(targetUrl) || "news.ycombinator.com";
                            return {
                                title: String(h.title || ""),
                                image: "https://www.google.com/s2/favicons?domain=" + encodeURIComponent(host) + "&sz=128",
                                isIcon: true,
                                points: Number(h.points || 0),
                                comments: Number(h.num_comments || 0),
                                author: String(h.author || ""),
                                tag: String(host),
                                time: String(root.timeAgo(h.created_at)),
                                url: String(targetUrl),
                                discussUrl: "https://news.ycombinator.com/item?id=" + h.objectID
                            };
                        });
                    }

                    if (parsed.length === 0) {
                        root.hasMore = false;
                        if (!wasAppend && storiesModel.count === 0) root.hasError = true;
                        return;
                    }

                    root.appendUnique(parsed);
                    root.currentPage++;
                    root.hasError = false;
                    return;
                } catch (e) {}

                if (!wasAppend) root.hasError = true;
            }
        }
    }

    Component.onCompleted: fetchNews(false)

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
                    text: "󰎕"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15)
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "Tech News"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    text: root.loading
                        ? "Fetching latest stories…"
                        : (storiesModel.count + " stories loaded · infinite scroll")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Refresh button
            Rectangle {
                Layout.preferredWidth: root.s(28)
                Layout.preferredHeight: root.s(28)
                radius: root.s(9)
                color: nRefMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : root.cardBg(false, false)
                border.width: 1
                border.color: root.cardBorder(nRefMa.containsMouse, ThemeBackend.mauve)
                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(13)
                    color: nRefMa.containsMouse || root.loading ? ThemeBackend.mauve : ThemeBackend.subtext0
                    RotationAnimator on rotation {
                        from: 0; to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: root.loading || root.loadingMore
                    }
                }

                MouseArea {
                    id: nRefMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.fetchNews(false)
                }
            }
        }

        // ── 2. Feed Filter Bar ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(34)
            radius: root.s(10)
            color: root.cardBg(false, false)
            border.width: 1
            border.color: root.cardBorder(false)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(3)
                spacing: root.s(4)

                Repeater {
                    model: root.feeds
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: root.activeFeed === modelData.id

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.s(7)
                        color: selected
                            ? Qt.alpha(ThemeBackend.mauve, 0.24)
                            : (feedMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
                        Behavior on color { ColorAnimation { duration: 130 } }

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
                            id: feedMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectFeed(modelData.id)
                        }
                    }
                }
            }
        }

        // ── 3. Infinite News List ──
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: newsList
                anchors.fill: parent
                clip: true
                spacing: root.s(8)
                model: storiesModel
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: root.s(400)

                onContentYChanged: {
                    if (!root.loading && !root.loadingMore && root.hasMore && storiesModel.count > 0) {
                        if (contentHeight > height && (contentY + height >= contentHeight - root.s(260))) {
                            root.fetchNews(true);
                        }
                    }
                }

                // Footer: Loading more spinner / End of feed
                footer: Item {
                    width: newsList.width
                    height: storiesModel.count > 0 ? root.s(42) : 0
                    visible: storiesModel.count > 0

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
                            text: root.loadingMore
                                ? "Loading more stories…"
                                : (root.hasMore ? "Load more stories" : "You've reached the end")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            color: root.loadingMore ? ThemeBackend.mauve : ThemeBackend.subtext0
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.loadingMore && root.hasMore
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.fetchNews(true)
                    }
                }

                // Empty / Initial Loading / Error overlay
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.loading || storiesModel.count === 0
                    spacing: root.s(8)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.hasError ? "󰅙" : (root.loading ? "󰎕" : "󰈈")
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(26)
                        color: root.hasError ? ThemeBackend.red : ThemeBackend.subtext0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.loading
                            ? "Loading headlines…"
                            : (root.hasError ? "Failed to load news" : "No stories available")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11.5)
                        color: ThemeBackend.subtext0
                    }
                    Rectangle {
                        visible: root.hasError && !root.loading
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: retryLbl.implicitWidth + root.s(18)
                        implicitHeight: root.s(26)
                        radius: root.s(8)
                        color: Qt.alpha(ThemeBackend.mauve, 0.22)
                        border.width: 1
                        border.color: Qt.alpha(ThemeBackend.mauve, 0.5)
                        Text {
                            id: retryLbl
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
                            onClicked: root.fetchNews(false)
                        }
                    }
                }

                delegate: Item {
                    id: delRoot
                    required property int index
                    required property string title
                    required property string image
                    required property bool isIcon
                    required property int points
                    required property int comments
                    required property string author
                    required property string tag
                    required property string time
                    required property string url
                    required property string discussUrl

                    readonly property bool isHero: index === 0 && !isIcon && image !== ""

                    width: ListView.view.width
                    height: isHero ? heroCard.implicitHeight : normalCard.implicitHeight

                    // ── A. Featured Hero Card (First Story) ──
                    Rectangle {
                        id: heroCard
                        visible: delRoot.isHero
                        width: parent.width
                        implicitHeight: heroCol.implicitHeight
                        radius: root.s(12)
                        color: root.cardBg(true, heroMa.containsMouse)
                        border.width: 1
                        border.color: root.cardBorder(heroMa.containsMouse, ThemeBackend.mauve)
                        clip: true
                        Behavior on color { ColorAnimation { duration: 130 } }
                        Behavior on border.color { ColorAnimation { duration: 130 } }

                        ColumnLayout {
                            id: heroCol
                            width: parent.width
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: root.s(138)
                                clip: true

                                Rectangle {
                                    anchors.fill: parent
                                    color: Qt.alpha(ThemeBackend.crust, 0.7)
                                    Text {
                                        anchors.centerIn: parent
                                        visible: heroImg.status !== Image.Ready
                                        text: "󰋩"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(24)
                                        color: ThemeBackend.overlay0
                                    }
                                }

                                Image {
                                    id: heroImg
                                    anchors.fill: parent
                                    source: delRoot.isHero ? delRoot.image : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize.width: 520
                                    sourceSize.height: 280
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: root.s(56)
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.78) }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.margins: root.s(8)
                                    implicitWidth: topBadgeTxt.implicitWidth + root.s(12)
                                    implicitHeight: root.s(20)
                                    radius: root.s(6)
                                    color: Qt.alpha(ThemeBackend.mauve, 0.92)
                                    Text {
                                        id: topBadgeTxt
                                        anchors.centerIn: parent
                                        text: "TOP STORY"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(8)
                                        font.bold: true
                                        font.letterSpacing: 0.6
                                        color: ThemeBackend.crust
                                    }
                                }

                                Rectangle {
                                    visible: delRoot.tag !== ""
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.margins: root.s(8)
                                    implicitWidth: heroTagTxt.implicitWidth + root.s(12)
                                    implicitHeight: root.s(19)
                                    radius: root.s(6)
                                    color: Qt.rgba(0, 0, 0, 0.62)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.16)
                                    Text {
                                        id: heroTagTxt
                                        anchors.centerIn: parent
                                        text: delRoot.tag
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(8.5)
                                        font.bold: true
                                        color: "#ffffff"
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.margins: root.s(10)
                                spacing: root.s(6)

                                Text {
                                    Layout.fillWidth: true
                                    text: delRoot.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12.5)
                                    font.bold: true
                                    color: ThemeBackend.text
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(8)

                                    Text {
                                        visible: delRoot.points >= 0
                                        text: "▲ " + delRoot.points
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        font.bold: true
                                        color: ThemeBackend.green
                                    }
                                    RowLayout {
                                        visible: delRoot.comments >= 0
                                        spacing: root.s(3)
                                        Text { text: "󰆉"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: ThemeBackend.subtext0 }
                                        Text { text: delRoot.comments; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); color: ThemeBackend.subtext0 }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: delRoot.author + (delRoot.time ? (" · " + delRoot.time) : "")
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        color: ThemeBackend.subtext0
                                        elide: Text.ElideRight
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
                                if (mouse.button === Qt.RightButton) root.copyLink(delRoot.url);
                                else Quickshell.execDetached(["xdg-open", delRoot.url]);
                            }
                        }
                    }

                    // ── B. Standard Thumbnail Article Card ──
                    Rectangle {
                        id: normalCard
                        visible: !delRoot.isHero
                        width: parent.width
                        implicitHeight: Math.max(root.s(78), normRow.implicitHeight + root.s(16))
                        radius: root.s(11)
                        color: root.cardBg(false, stMa.containsMouse)
                        border.width: 1
                        border.color: root.cardBorder(stMa.containsMouse, ThemeBackend.mauve)
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            id: normRow
                            anchors.fill: parent
                            anchors.margins: root.s(8)
                            spacing: root.s(10)

                            Rectangle {
                                Layout.preferredWidth: delRoot.isIcon ? root.s(46) : root.s(86)
                                Layout.preferredHeight: delRoot.isIcon ? root.s(46) : root.s(62)
                                Layout.alignment: Qt.AlignVCenter
                                radius: root.s(8)
                                color: Qt.alpha(ThemeBackend.crust, 0.55)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    visible: thumbImg.status !== Image.Ready
                                    text: delRoot.isIcon ? "󰖟" : "󰋩"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(18)
                                    color: ThemeBackend.overlay0
                                }

                                Image {
                                    id: thumbImg
                                    anchors.fill: parent
                                    anchors.margins: delRoot.isIcon ? root.s(9) : 0
                                    source: !delRoot.isHero ? delRoot.image : ""
                                    fillMode: delRoot.isIcon ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    sourceSize.width: delRoot.isIcon ? 64 : 200
                                    sourceSize.height: delRoot.isIcon ? 64 : 140
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: root.s(4)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(6)

                                    Rectangle {
                                        visible: delRoot.tag !== ""
                                        implicitWidth: Math.min(root.s(120), tagTxt.implicitWidth + root.s(10))
                                        implicitHeight: root.s(16)
                                        radius: root.s(5)
                                        color: Qt.alpha(ThemeBackend.blue, 0.16)
                                        Text {
                                            id: tagTxt
                                            anchors.centerIn: parent
                                            width: parent.width - root.s(8)
                                            text: delRoot.tag
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(8)
                                            font.bold: true
                                            color: ThemeBackend.blue
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                    }

                                    Text {
                                        visible: delRoot.time !== ""
                                        text: delRoot.time
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(8.5)
                                        color: ThemeBackend.overlay0
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        visible: stMa.containsMouse || root.copiedUrl === delRoot.url
                                        text: root.copiedUrl === delRoot.url ? "󰄬" : "󰌹"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(11)
                                        color: root.copiedUrl === delRoot.url ? ThemeBackend.green : ThemeBackend.subtext0
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.copyLink(delRoot.url)
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: delRoot.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11.5)
                                    font.weight: Font.Medium
                                    color: ThemeBackend.text
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(8)

                                    Text {
                                        visible: delRoot.points >= 0
                                        text: "▲ " + delRoot.points
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9)
                                        color: ThemeBackend.green
                                    }

                                    RowLayout {
                                        visible: delRoot.comments >= 0
                                        spacing: root.s(3)
                                        Text { text: "󰆉"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(9.5); color: cmtMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext0 }
                                        Text { text: delRoot.comments; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); color: cmtMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext0 }
                                        MouseArea {
                                            id: cmtMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: delRoot.discussUrl !== ""
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: Quickshell.execDetached(["xdg-open", delRoot.discussUrl])
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: delRoot.author
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9)
                                        color: ThemeBackend.subtext0
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: stMa
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) root.copyLink(delRoot.url);
                                else Quickshell.execDetached(["xdg-open", delRoot.url]);
                            }
                        }
                    }
                }
            }

            // ── Floating Back-to-Top Button ──
            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: root.s(10)
                width: root.s(32)
                height: root.s(32)
                radius: root.s(16)
                visible: opacity > 0.01
                opacity: newsList.contentY > root.s(360) ? 1.0 : 0.0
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
                    onClicked: newsList.positionViewAtBeginning()
                }
            }
        }
    }
}