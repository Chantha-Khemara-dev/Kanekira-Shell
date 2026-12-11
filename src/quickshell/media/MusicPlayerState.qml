import QtQuick
import QtQuick.Window
import Quickshell.Io
import Quickshell.Services.Mpris
import "../"

Item {
    id: root

    readonly property bool active: root.visible

    property bool spectrumRegistered: false

    function registerSpectrum() {
        if (!spectrumRegistered) {
            spectrumRegistered = true;
            Spectrum.registerConsumer();
        }
    }

    function unregisterSpectrum() {
        if (spectrumRegistered) {
            spectrumRegistered = false;
            Spectrum.unregisterConsumer();
        }
    }

    function s(val) { 
        return Scaler.s(val); 
    }

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60), s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    property int barCount: 60
    property var rawBarLevels: []

    Binding {
        target: root
        property: "rawBarLevels"
        value: Spectrum.barLevels
        when: root.active
    }

    property real bassLevel: 0.0
    property real kickLevel: 0.0

    onRawBarLevelsChanged: {
        if (!root.active) return;
        let source = rawBarLevels;
        if (!source || source.length === 0) {
            if (bassLevel !== 0.0) bassLevel = 0.0;
            if (kickLevel !== 0.0) kickLevel = 0.0;
            return;
        }
        let s0 = source[0] || 0.0;
        let s1 = source[1] || 0.0;
        let s2 = source[2] || 0.0;
        let s3 = source[3] || 0.0;
        let subBass = s0 * 0.50 + s1 * 0.35 + s2 * 0.15;
        let kickPunch = s1 * 0.30 + s2 * 0.45 + s3 * 0.25;
        let rawKick = subBass > kickPunch ? subBass : kickPunch;

        let nextKick = rawKick > 0.10 ? Math.min(1.0, Math.pow((rawKick - 0.10) / 0.90, 1.8) * 1.4) : 0.0;
        let nextBass = Math.max(0.0, Math.min(1.0, subBass * 0.6 + kickPunch * 0.4));
        if (bassLevel !== nextBass) bassLevel = nextBass;
        if (kickLevel !== nextKick) kickLevel = nextKick;
    }

    onActiveChanged: {
        if (!active) {
            localArtFetchDebounce.stop();
            if (bassLevel !== 0.0) bassLevel = 0.0;
            if (kickLevel !== 0.0) kickLevel = 0.0;
        }
    }

    property var playerList: {
        if (!Mpris.players || !Mpris.players.values) return [];
        let list = [];
        let vals = Mpris.players.values;
        for (let i = 0; i < vals.length; i++) {
            if (vals[i]) list.push(vals[i]);
        }
        return list;
    }

    property var manualPlayer: null

    property var targetPlayer: {
        if (manualPlayer) {
            for (let i = 0; i < playerList.length; i++) {
                if (playerList[i] === manualPlayer) return manualPlayer;
            }
        }
        return MprisController.activePlayer;
    }

    property bool hasTargetPlayer: targetPlayer !== null

    property var playerOptions: {
        let list = playerList;
        let names = [];
        let counts = {};
        for (let i = 0; i < list.length; i++) {
            let base = list[i].identity || list[i].desktopEntry || ("Player " + (i + 1));
            counts[base] = (counts[base] || 0) + 1;
        }
        for (let i = 0; i < list.length; i++) {
            let p = list[i];
            let base = p.identity || p.desktopEntry || ("Player " + (i + 1));
            if (counts[base] > 1 && p.trackTitle) {
                names.push(base + " (" + p.trackTitle + ")");
            } else {
                names.push(base);
            }
        }
        return names;
    }

    property int currentPlayerIndex: {
        if (!targetPlayer) return 0;
        for (let i = 0; i < playerList.length; i++) {
            if (playerList[i] === targetPlayer) return i;
        }
        return 0;
    }

    function selectPlayerByIndex(idx) {
        if (idx >= 0 && idx < playerList.length) {
            manualPlayer = playerList[idx];
            triggerLocalArtFetch();
        }
    }

    property real currentLivePosition: targetPlayer ? targetPlayer.position : 0

    Connections {
        target: root.targetPlayer
        function onPositionChanged() {
            if (!root.active) return;
            if (root.targetPlayer) root.currentLivePosition = root.targetPlayer.position;
        }
        function onPostTrackChanged() {
            if (!root.active) return;
            if (root.targetPlayer) root.currentLivePosition = root.targetPlayer.position;
            root.triggerLocalArtFetch();
        }
        function onTrackArtUrlChanged() {
            if (!root.active) return;
            root.triggerLocalArtFetch();
        }
        function onTrackTitleChanged() {
            if (!root.active) return;
            root.triggerLocalArtFetch();
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active && root.hasTargetPlayer && root.targetPlayer.isPlaying
        onTriggered: {
            if (root.targetPlayer) {
                if (typeof root.targetPlayer.positionChanged === "function") {
                    root.targetPlayer.positionChanged();
                }
                root.currentLivePosition = root.targetPlayer.position;
            }
        }
    }

    property string localArtUrl: ""
    property int localArtWidth: 0
    property string localArtTrack: ""
    property string localArtRawUrl: ""
    property string localGrad: ""
    property string localTextColor: ""
    property string localDeviceIcon: "󰓃"
    property string localDeviceName: "Speaker"

    Process {
        id: customArtFetchProc
        command: [
            "bash",
            Caching.qsDir + "/media/art_fetch.sh",
            root.targetPlayer ? (root.targetPlayer.dbusName || root.targetPlayer.identity || "") : "",
            root.targetPlayer ? (MprisController.artUrlOf(root.targetPlayer) || "") : "",
            root.targetPlayer ? (root.targetPlayer.trackTitle || "") : "",
            root.targetPlayer ? (root.targetPlayer.trackArtist || "") : ""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text.trim();
                if (txt !== "") {
                    try {
                        let d = JSON.parse(txt);
                        let track = d.playerId + "\n" + d.title + "\n" + d.artist;
                        let sameTrack = !!(d.title || d.artist) && track === root.localArtTrack && root.localArtUrl !== "";
                        let keepCurrent = sameTrack && (d.artUrl ? d.artUrl !== root.localArtUrl && d.artWidth < root.localArtWidth : root.localArtWidth > 0);
                        if (!keepCurrent) {
                            let carriedOver = track !== root.localArtTrack && !!d.artUrl && d.rawUrl === root.localArtRawUrl;
                            root.localArtTrack = track;
                            root.localArtRawUrl = d.rawUrl || "";
                            root.localArtWidth = carriedOver ? 0 : (d.artWidth || 0);
                            root.localArtUrl = d.artUrl || "";
                            root.localGrad = d.grad || "";
                            root.localTextColor = d.textColor || "#cdd6f4";
                        }
                        root.localDeviceIcon = d.deviceIcon || "󰓃";
                        root.localDeviceName = d.deviceName || "Speaker";
                    } catch(e) {}
                }
            }
        }
    }

    Timer {
        id: localArtFetchDebounce
        interval: 50
        repeat: false
        onTriggered: {
            if (!root.targetPlayer || root.targetPlayer === MprisController.activePlayer) return;
            customArtFetchProc.running = false;
            customArtFetchProc.running = true;
        }
    }

    function triggerLocalArtFetch() {
        if (root.targetPlayer && root.targetPlayer !== MprisController.activePlayer) {
            localArtFetchDebounce.restart();
        } else if (root.targetPlayer && root.targetPlayer === MprisController.activePlayer) {
            localArtFetchDebounce.stop();
            if (!MprisController.artUrl) {
                MprisController.queueFetch();
            }
        }
    }

    property string activeArtUrl: (targetPlayer && targetPlayer === MprisController.activePlayer) ? MprisController.artUrl : localArtUrl
    property string activeGrad: (targetPlayer && targetPlayer === MprisController.activePlayer) ? MprisController.grad : localGrad
    property string activeTextColor: (targetPlayer && targetPlayer === MprisController.activePlayer) ? MprisController.textColor : (localTextColor || "#cdd6f4")
    property string activeDeviceIcon: (targetPlayer && targetPlayer === MprisController.activePlayer) ? MprisController.deviceIcon : localDeviceIcon
    property string activeDeviceName: (targetPlayer && targetPlayer === MprisController.activePlayer) ? MprisController.deviceName : localDeviceName

    property var borderColors: {
        var defaultColors = [ThemeBackend.mauve || "#cba6f7", ThemeBackend.blue || "#89b4fa", ThemeBackend.red || "#f38ba8", ThemeBackend.mauve || "#cba6f7"];
        var gradSource = root.activeGrad || (typeof MprisController !== "undefined" ? MprisController.grad : "");
        if (!gradSource) return defaultColors;
        
        var hexRegex = /#[0-9a-fA-F]{6}/g;
        var matches = gradSource.match(hexRegex);
        
        if (matches && matches.length >= 3) {
            return [matches[0], matches[1], matches[2], matches[0]];
        }
        return defaultColors;
    }

    property color bc1: borderColors[0] || ThemeBackend.mauve || "#cba6f7"
    property color bc2: borderColors[1] || ThemeBackend.blue || "#89b4fa"
    property color bc3: borderColors[2] || ThemeBackend.red || "#f38ba8"
    property color bc4: borderColors[3] || ThemeBackend.mauve || "#cba6f7"

    // WCAG relative luminance / contrast helpers.
    function _lum(c) {
        function ch(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }
        return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
    }
    function _contrast(a, b) {
        var la = root._lum(a), lb = root._lum(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
    }
    // Album-art text colors are tuned for dark popups (pastel #cdd6f4-ish);
    // on a light theme they vanish into the cream background. Keep the hue but
    // push lightness away from the popup background until it reads clearly,
    // falling back to the theme text color.
    function readableOn(col, bg) {
        if (!bg) return col;
        var target = 4.5;
        if (root._contrast(col, bg) >= target) return col;
        var bgLight = root._lum(bg) > 0.4;
        var c = col;
        for (var i = 0; i < 8; i++) {
            c = bgLight ? Qt.darker(c, 1.35) : Qt.lighter(c, 1.25);
            if (root._contrast(c, bg) >= target) return c;
        }
        return ThemeBackend.text || col;
    }
    property color dynamicTextColor: {
        var base = ThemeBackend.text || "#cdd6f4";
        var rawCol = root.activeTextColor || (typeof MprisController !== "undefined" ? MprisController.textColor : "");
        if (rawCol) {
            var c = String(rawCol).trim();
            var match = c.match(/^(#[0-9a-fA-F]{6})/);
            if (match) base = match[1];
        }
        return root.readableOn(Qt.lighter(base, 1.0), ThemeBackend.base);
    }
}
