pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "../../"
import "../"

StyledOverlayWidget {
    id: root
    resizable: false

    readonly property var clientPattern: /discord|vesktop|webcord|legcord|armcord|equibop|dorion/i
    function isClient(node: var): bool {
        if (!node) return false;
        const props = node.properties ?? {};
        return root.clientPattern.test([props["application.process.binary"], props["application.name"], node.name].join(" "));
    }

    readonly property var allNodes: Audio.pipewireNodes()
    readonly property var callNode: root.allNodes.find(n => n && n.isStream && n.isSink && n.audio && root.isClient(n))
        ?? Audio.apps.find(n => root.isClient(n)) ?? null
    readonly property bool inCall: root.allNodes.some(n => n && n.isStream && !n.isSink && n.audio && root.isClient(n))
    readonly property bool micMuted: Audio.defaultSource?.audio?.muted ?? false
    readonly property bool soundMuted: Audio.defaultSink?.audio?.muted ?? false
    readonly property real callLevel: root.callNode?.audio?.volume ?? 0
    readonly property bool callMuted: root.callNode?.audio?.muted ?? false

    PwObjectTracker { objects: root.callNode ? [root.callNode] : [] }

    fact: root.inCall ? "In a call" : ""
    factColor: OverlayLook.colSuccess
    titlebarActionSymbol: "open_in_new"
    titlebarActionTooltip: "Open Discord"
    onTitlebarActionClicked: {
        OverlayController.hide();
        Quickshell.execDetached([
            "bash", "-c",
            "for app in vesktop legcord discord webcord armcord; do if command -v \"$app\" >/dev/null 2>&1; then exec \"$app\"; fi; done"
        ]);
    }

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(300 * root.d)
        implicitHeight: Math.round(156 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(10 * root.d)

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Math.round(8 * root.d)

                VoiceTile {
                    glyph: root.micMuted ? "mic_off" : "mic"
                    label: "Microphone"
                    detail: root.micMuted ? "Muted" : (Audio.defaultSource ? Audio.getNodeName(Audio.defaultSource) : "On")
                    toggled: root.micMuted
                    enabled: Audio.defaultSource?.audio !== undefined
                    onClicked: Audio.toggleMute(Audio.defaultSource)
                }
                VoiceTile {
                    glyph: root.soundMuted ? "headset_off" : "headphones"
                    label: "Sound"
                    detail: root.soundMuted ? "Muted" : (Audio.defaultSink ? Audio.getNodeName(Audio.defaultSink) : "On")
                    toggled: root.soundMuted
                    enabled: Audio.defaultSink?.audio !== undefined
                    onClicked: Audio.toggleMute(Audio.defaultSink)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.callNode !== null
                spacing: Math.round(8 * root.d)
                OverlayButton {
                    size: Math.round(28 * root.d)
                    glyph: root.callMuted ? "volume_off" : "record_voice_over"
                    tint: OverlayLook.colError
                    toggled: root.callMuted
                    tip: root.callMuted ? "Unmute" : "Mute"
                    onClicked: if (root.callNode?.audio) root.callNode.audio.muted = !root.callNode.audio.muted
                }
                Text {
                    text: "Call volume"
                    color: OverlayLook.colSubtext
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeMeta
                }
                OverlaySlider {
                    Layout.fillWidth: true
                    opacity: root.callMuted ? 0.45 : 1
                    value: root.callLevel
                    stepSize: 0.01
                    onMoved: value => { if (root.callNode?.audio) root.callNode.audio.volume = Math.max(0, Math.min(1, value)); }
                }
                Text {
                    Layout.preferredWidth: Math.round(34 * root.d)
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(root.callLevel * 100) + "%"
                    color: OverlayLook.colOnLayer1
                    font.family: OverlayLook.fontNumbers
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: OverlayLook.typeMeta
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.callNode === null
                elide: Text.ElideRight
                text: "The call's volume shows here while Discord plays."
                color: OverlayLook.colFaint
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeFootnote
            }
        }
    }

    component VoiceTile: Item {
        id: tile
        property string glyph
        property string label
        property string detail
        property bool toggled: false
        signal clicked()

        Layout.fillWidth: true
        Layout.fillHeight: true
        opacity: tile.enabled ? 1 : 0.45

        Rectangle {
            anchors.fill: parent
            radius: OverlayLook.roundingNormal
            color: tile.toggled
                ? (tileArea.containsMouse ? OverlayLook.alpha(OverlayLook.colError, 0.3) : OverlayLook.colErrorContainer)
                : (tileArea.containsMouse ? OverlayLook.colLayer2Hover : OverlayLook.colLayer2)
            scale: tile.enabled && tileArea.pressed ? 0.97 : 1.0
            Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }
            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Math.round(12 * root.d)
                spacing: Math.round(1 * root.d)
                MaterialIcon {
                    text: tile.glyph
                    iconSize: Math.round(24 * root.d)
                    fill: 1
                    color: tile.toggled ? OverlayLook.colOnErrorContainer : OverlayLook.colPrimary
                }
                Item { width: 1; height: Math.round(5 * root.d) }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: tile.label
                    color: tile.toggled ? OverlayLook.colOnErrorContainer : OverlayLook.colOnLayer1
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeBody
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: tile.detail
                    color: tile.toggled ? OverlayLook.colOnErrorContainer : OverlayLook.colSubtext
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeMeta
                }
            }
        }

        MouseArea {
            id: tileArea
            anchors.fill: parent
            enabled: tile.enabled
            hoverEnabled: true
            cursorShape: tile.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: tile.clicked()
        }
    }
}
