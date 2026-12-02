pragma Singleton
import QtQuick

QtObject {
    id: root

    property var bars: ({})
    property var docks: ({})
    property int overlayRevision: 0
    property var overlays: ({})

    function register(kind, screenName, window) {
        if (!screenName || !window) return;
        root[kind][screenName] = window;
    }

    function unregister(kind, screenName, window) {
        if (root[kind][screenName] === window) delete root[kind][screenName];
    }

    function setOverlayOpen(key, screenName, isOpen) {
        if (!key) return;
        let target = screenName || "*";
        let map = Object.assign({}, root.overlays);
        if (!map[target]) map[target] = {};
        else map[target] = Object.assign({}, map[target]);

        if (isOpen) map[target][key] = true;
        else delete map[target][key];

        root.overlays = map;
        root.overlayRevision++;
    }

    function hasOpenOverlay(screenName) {
        let _d = root.overlayRevision;
        let check = function(bucket) {
            if (!bucket) return false;
            for (let k in bucket) {
                if (bucket[k]) return true;
            }
            return false;
        };
        if (check(root.overlays["*"])) return true;
        if (screenName && check(root.overlays[screenName])) return true;
        return false;
    }
}
