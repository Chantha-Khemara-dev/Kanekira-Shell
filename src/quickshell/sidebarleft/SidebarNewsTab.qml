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

    property var stories: []
    property bool loading: false

    function fetchNews() {
        if (newsProc.running) return;
        loading = true;
        newsProc.command = ["curl", "-fsSL", "--max-time", "12", "https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=20"];
        newsProc.running = true;
    }

    Process {
        id: newsProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    let obj = JSON.parse(text);
                    if (obj && Array.isArray(obj.hits)) {
                        root.stories = obj.hits.map(h => ({
                            title: h.title || "",
                            points: h.points || 0,
                            comments: h.num_comments || 0,
                            author: h.author || "",
                            url: h.url || ("https://news.ycombinator.com/item?id=" + h.objectID)
                        }));
                        return;
                    }
                } catch (e) {}
                root.stories = [];
            }
        }
    }

    Component.onCompleted: fetchNews()

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: "󰎕  Top Tech News"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(13)
            font.weight: Font.DemiBold
            color: ThemeBackend.text
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            width: root.s(28); height: root.s(28); radius: root.s(14)
            color: nRefMa.containsMouse ? ThemeBackend.surface1 : "transparent"
            Text { anchors.centerIn: parent; text: "󰑐"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(14); color: ThemeBackend.subtext0 }
            MouseArea { id: nRefMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.fetchNews() }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.s(6)
        model: root.stories

        Text {
            anchors.centerIn: parent
            visible: root.loading || root.stories.length === 0
            text: root.loading ? "Loading headlines..." : "No stories available"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0
        }

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            implicitHeight: stCol.implicitHeight + root.s(16)
            radius: root.s(10)
            color: stMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)

            ColumnLayout {
                id: stCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(8)
                spacing: root.s(4)

                Text {
                    Layout.fillWidth: true
                    text: modelData.title
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.weight: Font.Medium
                    color: ThemeBackend.text
                    wrapMode: Text.Wrap
                }

                Text {
                    text: "▲ " + modelData.points + "  ·  󰆉 " + modelData.comments + "  ·  " + modelData.author
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: ThemeBackend.subtext0
                }
            }

            MouseArea {
                id: stMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["xdg-open", modelData.url])
            }
        }
    }
}
