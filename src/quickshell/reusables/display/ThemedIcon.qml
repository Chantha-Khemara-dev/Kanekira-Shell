import QtQuick
import "../../"

// App/system icon honoring the global icon-theme override
// (ThemeBackend.iconTheme, picked in Dock settings).
//
//   iconName: "firefox" | "kitty" | "/abs/path.png" | "file://..." | "image://icon/x"
//
// With no override set it resolves exactly like the old hand-rolled
// Quickshell.iconPath() + image://icon/ fallback, so existing behavior
// is unchanged. With an override it probes the chosen pack's files in
// order and finally falls back to the system provider, so icons a pack
// lacks still render (in the system look).
Image {
    id: root

    property string iconName: ""
    // Optional per-instance pack override (used by the Dock icon-theme
    // picker previews): a theme directory name to probe instead of the
    // global ThemeBackend.iconTheme, or forceSystem to always use the
    // system provider.
    property string themeOverride: ""
    property bool forceSystem: false
    // Alternative names probed inside the SAME pack after the primary
    // name and before the system fallback. Used by the Dock picker
    // previews so packs lacking e.g. "firefox" (Breeze ships
    // "internet-web-browser" instead) still show pack-native icons
    // instead of identical system lookalikes on every tile.
    property var fallbackNames: []
    // Picker previews probe several packs at once; the trimmed candidate
    // list (only layouts real packs ship) cuts failed file probes roughly
    // in half versus the full layout list.
    property bool trimmedCandidates: false
    // Delay the first load (ms). Mass-instantiated previews (icon-theme
    // grid) stagger their probes instead of flooding the image loader on
    // the frame the tab opens.
    property bool loadDelayed: false
    property int loadDelayMs: 0
    property bool _activated: !loadDelayed
    readonly property bool isReady: source !== "" && status === Image.Ready && !_exhausted
    readonly property bool isFailed: _exhausted

    property int _idx: 0
    property bool _exhausted: false
    readonly property string _theme: ThemeBackend.iconTheme
    readonly property var _cands: root._buildCandidates(root.forceSystem ? "" : (root.themeOverride || root._theme))

    function _buildCandidates(theme) {
        if (!root.iconName) return [];
        const ic = String(root.iconName);
        if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://"))
            return [ic];
        if (ic.startsWith("/"))
            return ["file://" + ic];
        const base = ic.replace(/\.(png|svg|xpm|ico)$/i, "");
        if (!theme) {
            if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
                const resolved = Quickshell.iconPath(ic) || Quickshell.iconPath(base);
                if (resolved && resolved.length > 0)
                    return [resolved.startsWith("/") ? "file://" + resolved : resolved];
            }
            return ["image://icon/" + base];
        }
        const cands = ThemeBackend.themedIconCandidatesFor(theme, base, root.trimmedCandidates);
        // Pack-internal fallbacks (generic equivalents like
        // "internet-web-browser" for "firefox") before the system look.
        const fbs = root.fallbackNames || [];
        for (let i = 0; i < fbs.length; i++) {
            const fb = String(fbs[i]).replace(/\.(png|svg|xpm|ico)$/i, "");
            if (!fb || fb === base) continue;
            const fbc = ThemeBackend.themedIconCandidatesFor(theme, fb, true);
            for (let j = 0; j < fbc.length; j++) cands.push(fbc[j]);
            if (fb === "folder") {
                // Places icons (e.g. Adwaita's folder.svg) live outside apps/.
                const roots = ThemeBackend._iconThemeRootsFor(theme);
                const psubs = [
                    "scalable/places/" + fb + ".svg",
                    "places/scalable/" + fb + ".svg",
                    "48x48/places/" + fb + ".svg",
                    "48x48/places/" + fb + ".png"
                ];
                for (let k = 0; k < roots.length; k++)
                    for (let m = 0; m < psubs.length; m++)
                        cands.push(roots[k] + "/" + psubs[m]);
            }
        }
        // System fallback (follows the pack's Inherits chain, unlike the
        // bare image://icon/ provider), then the provider as last resort.
        let pushedSystem = false;
        if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
            const resolved = Quickshell.iconPath(ic) || Quickshell.iconPath(base);
            if (resolved && resolved.length > 0) {
                cands.push(resolved.startsWith("/") ? "file://" + resolved : resolved);
                pushedSystem = true;
            }
        }
        if (!pushedSystem) cands.push("image://icon/" + base);
        return cands;
    }

    function _resetProbe() {
        _idx = 0;
        _exhausted = false;
    }

    onIconNameChanged: _resetProbe()
    onFallbackNamesChanged: _resetProbe()
    on_CandsChanged: _resetProbe()

    // Load off the GUI thread and rasterize SVGs near display size
    // (x2 for sharpness) instead of intrinsic size: heavy packs
    // (Candy) otherwise take seconds per icon. Call sites that set
    // sourceSize explicitly keep their own value.
    asynchronous: true
    property size _rasterSize: Qt.size(0, 0)
    function _syncRasterSize() {
        const s = (root.width > 0 && root.height > 0)
            ? Qt.size(Math.min(256, Math.max(16, Math.ceil(root.width * 2))),
                      Math.min(256, Math.max(16, Math.ceil(root.height * 2))))
            : Qt.size(0, 0);
        if (s.width !== root._rasterSize.width || s.height !== root._rasterSize.height)
            root._rasterSize = s;
    }
    // Debounced: syncing straight from width/height changes loops with
    // layout implicit-size negotiation (sourceSize -> implicit -> layout
    // -> width); settling first breaks the cycle and avoids spam churn.
    Timer {
        id: rasterSyncTimer
        interval: 50
        repeat: false
        onTriggered: root._syncRasterSize()
    }
    onWidthChanged: rasterSyncTimer.restart()
    onHeightChanged: rasterSyncTimer.restart()
    Component.onCompleted: _syncRasterSize()
    sourceSize: root._rasterSize

    Timer {
        running: root.loadDelayed && !root._activated
        interval: Math.max(0, root.loadDelayMs)
        repeat: false
        onTriggered: root._activated = true
    }

    onLoadDelayedChanged: if (!loadDelayed) _activated = true

    source: (!_activated || _exhausted) ? "" : (_idx < _cands.length ? _cands[_idx] : "")

    onStatusChanged: {
        if (status === Image.Error) {
            if (_idx < _cands.length - 1)
                _idx++;
            else
                _exhausted = true;
        }
    }
}
