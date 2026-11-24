pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../"
import "../"

StyledOverlayWidget {
    id: root
    resizable: false

    readonly property bool recording: RecordingState.isRecording
    factColor: OverlayLook.colError

    readonly property string savePath: {
        const configured = String(Config.getSetting("recordDir", "")).trim();
        if (configured.length > 0) return configured;
        return (Quickshell.env("XDG_VIDEOS_DIR") || ((Quickshell.env("HOME") || "") + "/Videos")) + "/Recordings";
    }
    readonly property string screenshotPath: {
        const configured = String(Config.getSetting("screenshotDir", "")).trim();
        if (configured.length > 0) return configured;
        return (Quickshell.env("XDG_PICTURES_DIR") || ((Quickshell.env("HOME") || "") + "/Pictures")) + "/Screenshots";
    }
    readonly property string audioMode: OverlayContext.audioMode
    readonly property var audioModes: OverlayContext.audioModes
    function audioLabel(mode: string): string { return OverlayContext.audioLabel(mode); }

    readonly property bool sinkMuted: Audio.defaultSink?.audio?.muted ?? false
    readonly property real sinkVolume: Audio.defaultSink?.audio?.volume ?? 1
    readonly property bool micMuted: Audio.defaultSource?.audio?.muted ?? false

    function shortHome(p: string): string {
        const home = Quickshell.env("HOME") || "";
        return home && p.startsWith(home) ? "~" + p.slice(home.length) : p;
    }

    property string diskFree: ""
    Process {
        id: diskQuery
        command: ["bash", "-c", "mkdir -p \"$1\" && df -BG --output=avail \"$1\"", "_", root.savePath]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.diskFree = lines.length > 1 ? lines[lines.length - 1].trim() : "";
            }
        }
    }

    Timer {
        interval: 10000
        running: root.benchOpen && root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!diskQuery.running) diskQuery.running = true
    }

    function openFolder(path: string): void {
        OverlayController.hide();
        Quickshell.execDetached(["bash", "-c", "mkdir -p \"$1\" && xdg-open \"$1\"", "_", path]);
    }

    function pickFolder(target: string): void {
        folderPickerProc.target = target;
        const startDir = target === "screenshots" ? root.screenshotPath : root.savePath;
        folderPickerProc.command = [
            "bash", "-c",
            "if command -v kdialog >/dev/null 2>&1; then kdialog --getexistingdirectory \"$1\"; " +
            "elif command -v zenity >/dev/null 2>&1; then zenity --file-selection --directory --filename=\"$1/\"; fi",
            "_", startDir
        ];
        OverlayContext.setNativeDialogVisible("recorder-folder", true);
        folderPickerProc.running = true;
    }

    Process {
        id: folderPickerProc
        property string target: "recordings"
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = text.trim();
                if (picked.length > 0) {
                    Config.setSetting(folderPickerProc.target === "screenshots" ? "screenshotDir" : "recordDir", picked);
                }
            }
        }
        onExited: OverlayContext.setNativeDialogVisible("recorder-folder", false)
    }

    Component.onDestruction: OverlayContext.setNativeDialogVisible("recorder-folder", false)

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(340 * root.d)
        implicitHeight: column.implicitHeight

        ColumnLayout {
            id: column
            anchors.fill: parent
            spacing: Math.round(8 * root.d)

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(92 * root.d)

                RowLayout {
                    anchors.fill: parent
                    spacing: Math.round(8 * root.d)
                    opacity: root.recording ? 0 : 1
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: OverlayLook.revealDuration } }
                    OverlayCaptureTile {
                        glyph: "screen_record"
                        label: "Record region"
                        detail: root.audioLabel(root.audioMode)
                        onClicked: OverlayContext.recordRegion()
                    }
                    OverlayCaptureTile {
                        glyph: "capture"
                        label: "Record screen"
                        detail: root.audioLabel(root.audioMode)
                        onClicked: OverlayContext.recordScreen()
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    opacity: root.recording ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: OverlayLook.revealDuration } }
                    radius: OverlayLook.roundingNormal
                    color: OverlayLook.colErrorContainer

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(16 * root.d)
                        anchors.rightMargin: Math.round(12 * root.d)
                        spacing: Math.round(12 * root.d)

                        Rectangle {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: Math.round(10 * root.d)
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: OverlayLook.colError
                            SequentialAnimation on opacity {
                                running: root.recording && root.visible
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 0
                            Text {
                                text: OverlayContext.elapsed(RecordingState.recSeconds)
                                color: OverlayLook.colOnErrorContainer
                                font.family: OverlayLook.fontNumbers
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: OverlayLook.typeFigure
                                font.weight: Font.DemiBold
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: "Recording · " + root.audioLabel(root.audioMode)
                                color: OverlayLook.colOnErrorContainer
                                opacity: 0.78
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeMeta
                            }
                        }
                        OverlayButton {
                            Layout.alignment: Qt.AlignVCenter
                            size: Math.round(36 * root.d)
                            strong: true
                            tint: OverlayLook.colError
                            glyph: "stop"
                            label: "Stop"
                            tip: "Stop recording"
                            onClicked: OverlayContext.stopRecording()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(8 * root.d)
                OverlayButton {
                    Layout.fillWidth: true
                    filled: true
                    size: Math.round(36 * root.d)
                    glyphSize: Math.round(18 * root.d)
                    glyph: "screenshot_region"
                    label: "Screenshot"
                    tip: "Screenshot region"
                    onClicked: OverlayContext.screenshotRegion()
                }
                OverlayButton {
                    Layout.fillWidth: true
                    filled: true
                    size: Math.round(36 * root.d)
                    glyphSize: Math.round(18 * root.d)
                    glyph: "content_copy"
                    label: "Copy screen"
                    tip: "Clipboard only"
                    onClicked: OverlayContext.copyScreen()
                }
            }

            OverlaySegments {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(4 * root.d)
                enabled: !root.recording
                opacity: enabled ? 1 : 0.5
                accessibleName: "Audio"
                options: root.audioModes
                current: root.audioMode
                onPicked: value => OverlayContext.setAudioMode(value)
            }

            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(14 * root.d)
                Fact {
                    visible: root.audioMode === "system" || root.audioMode === "both"
                    glyph: root.sinkMuted ? "volume_off" : "volume_up"
                    text: Math.round(root.sinkVolume * 100) + "%"
                    warn: root.sinkMuted
                }
                Fact {
                    visible: root.audioMode === "microphone" || root.audioMode === "both"
                    glyph: root.micMuted ? "mic_off" : "mic"
                    text: root.micMuted ? "OFF" : "ON"
                    warn: root.micMuted
                }
                Fact {
                    visible: root.diskFree.length > 0
                    glyph: "storage"
                    text: root.diskFree + " free"
                }
            }

            Item { Layout.fillHeight: true }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: OverlayLook.colHairline
            }
            FolderRow {
                glyph: "movie"
                title: "Recordings"
                path: root.savePath
                onOpenRequested: root.openFolder(root.savePath)
                onChangeRequested: root.pickFolder("recordings")
            }
            FolderRow {
                glyph: "image"
                title: "Screenshots"
                path: root.screenshotPath
                onOpenRequested: root.openFolder(root.screenshotPath)
                onChangeRequested: root.pickFolder("screenshots")
            }
        }
    }

    component Fact: Row {
        id: factRow
        property string glyph
        property string text
        property bool warn: false
        spacing: Math.round(4 * root.d)
        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: factRow.glyph
            iconSize: Math.round(14 * root.d)
            color: factRow.warn ? OverlayLook.colError : OverlayLook.colSubtext
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: factRow.text
            color: factRow.warn ? OverlayLook.colError : OverlayLook.colSubtext
            font.family: OverlayLook.fontNumbers
            font.features: ({ "tnum": 1 })
            font.pixelSize: OverlayLook.typeMeta
        }
    }

    component FolderRow: RowLayout {
        id: folderRow
        property string glyph
        property string title
        property string path
        signal openRequested()
        signal changeRequested()
        Layout.fillWidth: true
        spacing: Math.round(8 * root.d)
        MaterialIcon {
            Layout.leftMargin: Math.round(4 * root.d)
            text: folderRow.glyph
            iconSize: Math.round(16 * root.d)
            color: OverlayLook.colSubtext
        }
        Text {
            text: folderRow.title
            color: OverlayLook.colOnLayer1
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeMeta
            font.weight: Font.Medium
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideMiddle
            text: root.shortHome(folderRow.path)
            color: OverlayLook.colSubtext
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeMeta
        }
        OverlayButton {
            size: Math.round(26 * root.d)
            glyph: "folder_open"
            tip: "Open folder"
            onClicked: folderRow.openRequested()
        }
        OverlayButton {
            size: Math.round(26 * root.d)
            glyph: "drive_file_move"
            tip: "Change folder"
            onClicked: folderRow.changeRequested()
        }
    }
}
