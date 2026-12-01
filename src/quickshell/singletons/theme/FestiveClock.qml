pragma Singleton
import QtQuick
import "../../"

Item {
    id: root

    property int _refCount: 0
    readonly property bool active: _refCount > 0
    property real time: 0
    property real tickRate: 30
    property real lastTick: 0

    function subscribe() { _refCount++; }
    function unsubscribe() { _refCount = Math.max(0, _refCount - 1); }
    function acquire() { subscribe(); }
    function release() { unsubscribe(); }

    Timer {
        interval: Math.round(1000 / root.tickRate)
        repeat: true
        running: root.active
        onRunningChanged: if (running) root.lastTick = Date.now()
        onTriggered: {
            let now = Date.now();
            root.time += Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
        }
    }
}
