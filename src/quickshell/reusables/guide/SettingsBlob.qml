import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

Rectangle {
    id: root
    Layout.fillWidth: true

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void root.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property int brutalBorder: Math.max(2, Math.round(root.width > 0 ? (root.width * 0.002 + 1.5) : 2))

    readonly property bool isSettingsBlob: true

    // In brutal mode the blob's ink border is drawn around the whole section.
    // Insetting the content column by the border width keeps that border
    // visible as a clean outline instead of leaking out as stray black ticks
    // wherever inset content (SettingsGroup sub-rows, rounded nested cards)
    // stops covering it.
    readonly property int brutalInset: root.isBrutal ? root.brutalBorder : 0

    property real cornerRadius: root.isBrutal ? 9 : ThemeBackend.borderRadius
    property color baseColor: root.isBrutal ? root.brutalCream : Qt.alpha(ThemeBackend.surface0, 0.58)

    default property alias content: blobCol.data

    // macOS cards use ThemeBackend.macosCardColor (a boosted full-card variant
    // of the chip tint) so every blob stays visible as a card and matches the
    // row fill used by SettingsRow on tabs without blob grouping.

    radius: root.cornerRadius
    color: root.isBrutal ? root.baseColor : (blobGlass.active ? "transparent" : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : root.baseColor))
    border.width: root.isBrutal ? root.brutalBorder : 1
    border.color: root.isBrutal ? root.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : ThemeBackend.subtleBorder(0.11))
    clip: true

    implicitHeight: blobCol.implicitHeight + root.brutalInset * 2
    Layout.preferredHeight: implicitHeight

    GlassFill {
        id: blobGlass
        visible: !root.isBrutal && !ThemeBackend.macosBlur
        anchors.fill: parent
        radius: root.cornerRadius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.26
    }

    ColumnLayout {
        id: blobCol
        readonly property bool isBlobColumn: true
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.brutalInset
        anchors.rightMargin: root.brutalInset
        anchors.topMargin: root.brutalInset
        spacing: 0
    }
}