pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.services

Scope {
    id: root
    readonly property var focusedScreen: GlobalStates.focusedScreen
    readonly property string focusedMonitorName: focusedScreen?.name ?? ""
    readonly property var defaultScreen: focusedScreen ?? GlobalStates.primaryScreen
    readonly property string defaultMonitorName: defaultScreen?.name ?? focusedMonitorName
    property string _pendingSurface: ""
    property string _pendingLauncherMode: ""

    Process {
        id: niriOutputDetector
        property string _buffer: ""
        stdout: SplitParser { onRead: data => niriOutputDetector._buffer += data + "\n" }
        onExited: (code, status) => {
            let monitorName = ""
            if (code === 0 && niriOutputDetector._buffer) {
                try { monitorName = JSON.parse(niriOutputDetector._buffer).name || "" }
                catch (error) {}
            }
            niriOutputDetector._buffer = ""
            if (!monitorName) monitorName = root.defaultMonitorName
            root._pendingSurface = ""
            root._pendingLauncherMode = ""
            root._openWithMonitor(monitorName)
        }
    }

    function _openOnFocusedMonitor(surface: string, launcherMode: string): void {
        if (CompositorService.isUmbriel) {
            root._openWithMonitor(NiriService.currentOutput || root.defaultMonitorName)
            return
        }
        if (CompositorService.isNiri) {
            if (niriOutputDetector.running) return
            root._pendingSurface = surface
            root._pendingLauncherMode = launcherMode
            niriOutputDetector.exec(["niri", "msg", "-j", "focused-output"])
            return
        }
        root._openWithMonitor(root.defaultMonitorName)
    }

    function _openWithMonitor(monitorName: string): void {
        GlobalStates.coverflowSelectorOpen = false
        GlobalStates.wallpaperLauncherOpen = false
        GlobalStates.wallpaperSelectorTargetMonitor = monitorName || ""
        Config.setNestedValue("wallpaperSelector.targetMonitor", monitorName || "")
        GlobalStates.wallpaperSelectorOpen = true
    }

    function toggleCoverflow(): void {
        root.toggle()
    }

    function toggle(): void {
        if (Config.options?.wallpaperSelector?.useSystemFileDialog ?? false) {
            Wallpapers.openFallbackPicker(Appearance.m3colors.darkmode)
            return
        }
        if (GlobalStates.wallpaperSelectorOpen || GlobalStates.wallpaperLauncherOpen || GlobalStates.coverflowSelectorOpen) {
            GlobalStates.wallpaperSelectorOpen = false
            GlobalStates.wallpaperLauncherOpen = false
            GlobalStates.coverflowSelectorOpen = false
            return
        }
        const explicitMonitor = GlobalStates.wallpaperSelectorTargetMonitor
            || (Config.options?.wallpaperSelector?.targetMonitor ?? "")
        const explicitTarget = Config.options?.wallpaperSelector?.selectionTarget ?? "main"
        if (!explicitMonitor && explicitTarget === "main")
            Config.setNestedValue("wallpaperSelector.selectionTarget", Wallpapers.familyTarget())
        if (explicitMonitor)
            root._openWithMonitor(explicitMonitor)
        else
            root._openOnFocusedMonitor("grid", "")
    }

    function openLauncher(mode: string): void {
        root.toggle()
    }

    IpcHandler {
        target: "wallpaperSelector"
        function toggle(): void { root.toggle() }
        function open(): void {
            if (!GlobalStates.wallpaperSelectorOpen
                    && !GlobalStates.wallpaperLauncherOpen
                    && !GlobalStates.coverflowSelectorOpen)
                root.toggle()
        }
        function close(): void {
            GlobalStates.wallpaperSelectorOpen = false
            GlobalStates.wallpaperLauncherOpen = false
            GlobalStates.coverflowSelectorOpen = false
        }
        function openLauncher(mode: string): void { root.openLauncher(mode) }
        function toggleOnMonitor(monitorName: string): void {
            if (monitorName) {
                GlobalStates.wallpaperSelectorTargetMonitor = monitorName
                Config.setNestedValue("wallpaperSelector.targetMonitor", monitorName)
            }
            root.toggle()
        }
        function random(): void { Wallpapers.randomFromCurrentFolder() }
        function next(): string { return Wallpapers.nextWallpaper() || "no wallpaper in " + Wallpapers.shuffleFolder }
        function shuffle(value: string): string {
            const minutes = parseInt(value)
            if (value === "on" || value === "off")
                Config.setNestedValue("background.autoWallpaper.enable", value === "on")
            else if (minutes >= 1 && minutes <= 1440)
                Config.setNestedValues({ "background.autoWallpaper.enable": true, "background.autoWallpaper.intervalMinutes": minutes })
            else if (value !== "status" && value !== "")
                return "Use on, off, a number of minutes (1-1440) or status"
            const enabled = value === "on" || minutes >= 1 || (value !== "off" && Wallpapers.autoWallpaperEnabled)
            const every = minutes >= 1 ? minutes : Wallpapers.autoWallpaperInterval
            return enabled ? `on, every ${every} min, from ${Wallpapers.shuffleFolder} (${Wallpapers.shuffleCount} wallpapers)` : "off"
        }
        function set(path: string): void { Wallpapers.select(path) }
        function applyFromSettings(path: string, target: string, monitorName: string, colorsOnly: string): void {
            const dark = Appearance.m3colors.darkmode
            if (colorsOnly === "true") {
                Wallpapers.applyColorsOnly(path, dark)
                return
            }
            Wallpapers.applySelectionTarget(path, target || "main", dark, monitorName || "")
        }
        function preview(path: string): void { Wallpapers.previewWallpaper(path, "") }
        function cancelPreview(): void { Wallpapers.cancelWallpaperPreview() }
        function browse(source: string, query: string): void {
            GlobalStates.wallpaperSelectorSource = ["library", "favorites", "wallhaven", "konachan", "yandere", "live"].includes(source) ? source : "library"
            GlobalStates.wallpaperSelectorQuery = query === "-" ? "" : query
            if (!GlobalStates.wallpaperSelectorOpen)
                root.toggle()
        }
        function favorite(path: string): string {
            const file = FileUtils.trimFileProtocol(path === "-" || path === "" ? Wallpapers.desktopWallpaperPath(root.focusedMonitorName) : path)
            if (file.length === 0) return "No wallpaper to favourite"
            const name = file.split("/").pop()
            return Wallpapers.toggleFavorite({ key: file, path: file, title: name.replace(/\.[^.]+$/, ""), video: Wallpapers.isVideoFile(file) })
                ? "added " + file : "removed " + file
        }
        function favorites(): string { return JSON.stringify(Wallpapers.favorites.map(entry => entry.web && !entry.path ? entry.page || entry.file : entry.path)) }
        function kind(name: string): string {
            if (!["all", "still", "live", "gif"].includes(name))
                return "Unknown kind: all, still, live or gif"
            GlobalStates.wallpaperSelectorKind = ""
            GlobalStates.wallpaperSelectorKind = name
            return name
        }
        function move(step: int): string {
            if (!GlobalStates.wallpaperSelectorOpen) return "The picker is closed"
            GlobalStates.wallpaperSelectorMoveRequested(step)
            return "moved " + step
        }
        function status(): string {
            return JSON.stringify({
                style: "serpantinum",
                gridOpen: GlobalStates.wallpaperSelectorOpen,
                launcherOpen: false,
                coverflowOpen: false,
                targetMonitor: GlobalStates.wallpaperSelectorTargetMonitor
                    || (Config.options?.wallpaperSelector?.targetMonitor ?? ""),
                focusedMonitor: root.focusedMonitorName,
                selectionTarget: Wallpapers.currentSelectionTarget(),
                multiMonitor: Config.options?.background?.multiMonitor?.enable ?? false,
                kind: GlobalStates.wallpaperSelectorKindActive,
                shown: root.shownWallpapers()
            })
        }
    }

    function shownWallpapers(): var {
        const out = {}
        const map = WallpaperListener.effectivePerMonitor ?? {}
        for (const name in map)
            out[name] = map[name]?.path ?? ""
        return out
    }

    IpcHandler {
        target: "coverflowSelector"
        function toggle(): void { root.toggle() }
        function open(): void {
            if (!GlobalStates.wallpaperSelectorOpen)
                root.toggle()
        }
        function close(): void {
            GlobalStates.wallpaperSelectorOpen = false
            GlobalStates.coverflowSelectorOpen = false
        }
    }

    Loader {
        active: CompositorService.isHyprland
        sourceComponent: Item {
            GlobalShortcut { name: "wallpaperSelectorToggle"; description: "Toggle wallpaper selector"; onPressed: root.toggle() }
            GlobalShortcut { name: "wallpaperSelectorRandom"; description: "Select random wallpaper in current folder"; onPressed: Wallpapers.randomFromCurrentFolder() }
            GlobalShortcut { name: "coverflowSelectorToggle"; description: "Toggle coverflow wallpaper selector"; onPressed: root.toggle() }
        }
    }
}
