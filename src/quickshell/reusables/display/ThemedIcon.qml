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
        const cands = ThemeBackend.themedIconCandidatesFor(theme, base);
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
    on_CandsChanged: _resetProbe()

    source: _exhausted ? "" : (_idx < _cands.length ? _cands[_idx] : "")

    onStatusChanged: {
        if (status === Image.Error) {
            if (_idx < _cands.length - 1)
                _idx++;
            else
                _exhausted = true;
        }
    }
}
