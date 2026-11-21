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

    readonly property var days: ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]
    readonly property var dayLabels: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    property int selectedDay: (new Date().getDay() + 6) % 7
    property string searchQuery: ""
    property var items: []
    property bool loading: false
    property string errorMessage: ""

    // Jikan (api.jikan.moe) is unreachable from this network, so use AniList's
    // GraphQL API instead. It is reachable and needs no key.
    function fetchAnime() {
        if (animeProc.running) animeProc.running = false;
        loading = true;
        errorMessage = "";

        const search = searchQuery.trim();
        let query, variables;
        if (search !== "") {
            query = "query ($s: String) { Page(page: 1, perPage: 20) { media(search: $s, type: ANIME, sort: POPULARITY_DESC) { title { romaji english userPreferred } averageScore episodes coverImage { medium large } siteUrl } } }";
            variables = { s: search };
        } else {
            query = "query { Page(page: 1, perPage: 50) { media(type: ANIME, status: RELEASING, sort: POPULARITY_DESC) { title { romaji english userPreferred } averageScore episodes coverImage { medium large } siteUrl nextAiringEpisode { airingAt episode } } } }";
            variables = {};
        }
        const body = JSON.stringify({ query: query, variables: variables });
        animeProc.command = ["curl", "-fsSL", "--max-time", "15", "-X", "POST",
            "-H", "Content-Type: application/json", "--data", body,
            "https://graphql.anilist.co"];
        animeProc.running = true;
        // Guarantee we never sit on "Loading..." forever if the network stalls.
        loadTimeout.restart();
    }

    Process {
        id: animeProc
        stdout: StdioCollector {
            onStreamFinished: {
                loadTimeout.stop();
                root.loading = false;
                try {
                    const obj = JSON.parse(text);
                    const media = obj && obj.data && obj.data.Page && obj.data.Page.media;
                    if (Array.isArray(media)) {
                        const isSearch = root.searchQuery.trim() !== "";
                        const out = [];
                        for (const a of media) {
                            let eps = a.episodes ? (a.episodes + " ep") : "Ongoing";
                            if (!isSearch) {
                                // Airing schedule: keep only shows airing on the selected weekday.
                                const next = a.nextAiringEpisode;
                                if (!next || !next.airingAt) continue;
                                const d = new Date(next.airingAt * 1000);
                                const day = (d.getDay() + 6) % 7; // Mon=0 ... Sun=6
                                if (day !== root.selectedDay) continue;
                                eps = "Ep " + (next.episode || "?") + " · " + root.dayLabels[day];
                            }
                            out.push({
                                title: (a.title && (a.title.userPreferred || a.title.romaji || a.title.english)) || "",
                                score: a.averageScore ? String(a.averageScore) : "-",
                                eps: eps,
                                img: (a.coverImage && (a.coverImage.large || a.coverImage.medium)) || "",
                                url: a.siteUrl || ""
                            });
                        }
                        root.items = out;
                        if (out.length === 0 && !isSearch)
                            root.errorMessage = "No shows airing on " + root.dayLabels[root.selectedDay];
                        return;
                    }
                } catch (e) {
                    root.errorMessage = "Could not reach AniList";
                }
                root.items = [];
                if (!root.errorMessage) root.errorMessage = "Could not load anime";
            }
        }
    }

    Timer {
        id: loadTimeout
        interval: 20000
        onTriggered: {
            if (animeProc.running) animeProc.running = false;
            if (root.loading) {
                root.loading = false;
                root.items = [];
                root.errorMessage = "Could not reach AniList (network timeout)";
            }
        }
    }

    Component.onCompleted: fetchAnime()

    // Search bar
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.s(34)
        radius: root.s(10)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
        border.width: 1
        border.color: searchIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

        TextInput {
            id: searchIn
            anchors.fill: parent
            anchors.leftMargin: root.s(10)
            anchors.rightMargin: root.s(10)
            verticalAlignment: TextInput.AlignVCenter
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            clip: true
            onAccepted: { root.searchQuery = text; root.fetchAnime(); }

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: parent.text === ""
                text: "󰍉  Search anime (empty = airing schedule)..."
                color: ThemeBackend.overlay0
                font: parent.font
            }
        }
    }

    // Day selector pills
    RowLayout {
        Layout.fillWidth: true
        visible: root.searchQuery.trim() === ""
        spacing: root.s(3)

        Repeater {
            model: root.dayLabels
            delegate: Rectangle {
                required property int index
                required property string modelData
                readonly property bool act: root.selectedDay === index
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(26)
                radius: root.s(7)
                color: act ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                Text {
                    anchors.centerIn: parent
                    text: modelData
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.weight: act ? Font.Bold : Font.Normal
                    color: act ? ThemeBackend.crust : ThemeBackend.subtext1
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.selectedDay = index; root.fetchAnime(); }
                }
            }
        }
    }

    // List
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.s(6)
        model: root.items

        Text {
            anchors.centerIn: parent
            visible: root.items.length === 0
            text: root.loading ? "Loading anime..." : (root.errorMessage || "No results")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0
        }

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            height: root.s(66)
            radius: root.s(10)
            color: anMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(6)
                spacing: root.s(10)

                Rectangle {
                    width: root.s(42); height: root.s(54); radius: root.s(6)
                    color: ThemeBackend.surface1; clip: true
                    Image { anchors.fill: parent; source: modelData.img; fillMode: Image.PreserveAspectCrop; asynchronous: true }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(3)
                    Text {
                        Layout.fillWidth: true
                        text: modelData.title
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                    }
                    Text {
                        text: "★ " + modelData.score + "  ·  " + modelData.eps
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.subtext0
                    }
                }
            }

            MouseArea {
                id: anMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { if (modelData.url) Quickshell.execDetached(["xdg-open", modelData.url]); }
            }
        }
    }
}
