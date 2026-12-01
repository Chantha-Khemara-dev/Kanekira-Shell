pragma Singleton
import QtQuick

QtObject {
    readonly property int layoutDirection: Qt.LeftToRight

    readonly property var dict: ({
        "wallpaper.filters.all": "All",
        "wallpaper.filters.history": "History",
        "wallpaper.filters.vid": "Video",
        "wallpaper.notifications.downloading": "Downloading...",
        "wallpaper.notifications.type_to_search": "Type to search...",
        "wallpaper.notifications.search_paused": "Search paused",
        "wallpaper.notifications.searching_ddg": "Searching...",
        "wallpaper.notifications.generating_thumbnails": "Generating thumbnails...",
        "wallpaper.notifications.no_wallpapers_found": "No wallpapers found",
        "wallpaper.notifications.favorites": "Favorites",
        "wallpaper.notifications.videos": "Videos",
        "wallpaper.notifications.history": "Applied",
        "wallpaper.notifications.recently_added": "Recently added"
    })

    function t(key, fallback) {
        if (dict[key] !== undefined) return dict[key];
        if (fallback !== undefined) return fallback;
        let parts = String(key || "").split(".");
        return parts.length > 0 ? parts[parts.length - 1] : "";
    }
}
