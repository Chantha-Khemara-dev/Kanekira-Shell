import QtQuick

QtObject {
    id: gate

    property var target: null
    property string acquire: "subscribe"
    property string release: "unsubscribe"
    property bool wanted: false
    property bool active: false
    property bool ready: false
    // Optional argument forwarded to the acquire/release functions
    // (e.g. SysData.acquireHistory(interval)). UsageFaceGraphBase sets
    // this; without the property QML rejected the whole gate element
    // ("Cannot assign to non-existent property"), which made every
    // graph face fail to instantiate and render blank.
    property var acquireArg: undefined
    property var _activeArg: undefined

    function sync() {
        if (!ready || !target) return;
        if (wanted && !active) {
            active = true;
            _activeArg = acquireArg;
            if (typeof target[acquire] === "function") target[acquire](_activeArg);
        } else if (wanted && active && _activeArg !== acquireArg) {
            // Argument changed while subscribed (e.g. update rate):
            // release the old subscription, acquire the new one.
            if (typeof target[release] === "function") target[release](_activeArg);
            _activeArg = acquireArg;
            if (typeof target[acquire] === "function") target[acquire](_activeArg);
        } else if (!wanted && active) {
            active = false;
            if (typeof target[release] === "function") target[release](_activeArg);
            _activeArg = undefined;
        }
    }

    onWantedChanged: sync()
    onAcquireArgChanged: sync()
    Component.onCompleted: {
        ready = true;
        sync();
    }
    Component.onDestruction: {
        if (active && target) {
            active = false;
            if (typeof target[release] === "function") target[release](_activeArg);
            _activeArg = undefined;
        }
    }
}
