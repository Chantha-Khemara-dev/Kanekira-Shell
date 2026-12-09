pragma Singleton
import QtQuick
import Quickshell
import "../../"

// Path surface used by ported iNiR modules (InnerTune / YtMusic).
// Keeps state, cache and helper scripts inside the serpantinum tree.
Item {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string statePath: (typeof Caching !== "undefined" && Caching.stateDir)
        ? Caching.stateDir : (home + "/.local/state/serpantinum")
    readonly property string stateUserPath: statePath + "/user"
    readonly property string cachePath: (typeof Caching !== "undefined" && Caching.cacheDir)
        ? Caching.cacheDir : (home + "/.cache/serpantinum")
    readonly property string shellConfig: home + "/.config/serpantinum"
    readonly property string scriptPath: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? (Caching.serpantinumDir + "/../scripts")
        : (home + "/.config/quickshell/serpantinum/scripts")

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", root.stateUserPath, root.cachePath + "/ytmusic", root.shellConfig]);
    }
}
