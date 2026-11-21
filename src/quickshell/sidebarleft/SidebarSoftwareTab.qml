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

    property var pkgs: []
    property bool loading: false

    function searchPkgs(q) {
        let term = String(q || "").trim();
        if (term === "") { pkgs = []; return; }
        if (pkgProc.running) pkgProc.running = false;
        loading = true;
        pkgProc.command = ["sh", "-c", "pacman -Ss -- \"$1\" 2>/dev/null | awk 'NR%2==1{repo_pkg=$1; ver=$2; inst=(index($0,\"[installed\")>0?\"1\":\"0\")} NR%2==0{gsub(/^[ \\t]+/,\"\",$0); print repo_pkg \"\\t\" ver \"\\t\" inst \"\\t\" $0}' | head -n 30", "sh", term];
        pkgProc.running = true;
    }

    Process {
        id: pkgProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                let lines = text.trim() === "" ? [] : text.trim().split("\n");
                root.pkgs = lines.map(l => {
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
        Layout.preferredHeight: root.s(34)
        radius: root.s(10)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
        border.width: 1
        border.color: pkgIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

        TextInput {
            id: pkgIn
            anchors.fill: parent
            anchors.leftMargin: root.s(10)
            anchors.rightMargin: root.s(10)
            verticalAlignment: TextInput.AlignVCenter
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            clip: true
            onAccepted: root.searchPkgs(text)

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: parent.text === ""
                text: "󰏖  Search Arch packages (press Enter)..."
                color: ThemeBackend.overlay0
                font: parent.font
            }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: root.s(6)
        model: root.pkgs

        Text {
            anchors.centerIn: parent
            visible: root.loading || root.pkgs.length === 0
            text: root.loading ? "Searching packages..." : "Type a package name and press Enter"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0
        }

        delegate: Rectangle {
            required property var modelData
            width: ListView.view.width
            implicitHeight: pkCol.implicitHeight + root.s(14)
            radius: root.s(10)
            color: pkMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)

            ColumnLayout {
                id: pkCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(8)
                spacing: root.s(2)

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: modelData.full
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: modelData.installed
                        text: "Installed"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.green
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.desc
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                }
            }

            MouseArea {
                id: pkMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    let cmd = modelData.installed
                        ? ("sudo pacman -Rns " + modelData.name + "; read -p 'Press Enter...'")
                        : ("sudo pacman -S " + modelData.name + "; read -p 'Press Enter...'");
                    Quickshell.execDetached(["kitty", "-e", "sh", "-c", cmd]);
                }
            }
        }
    }
}
