import QtQuick
import "../../"

// Dedicated tab for high-quality animated/4K live wallpapers (motionbgs.com).
// Reuses the wallpaper browser with a fixed provider and a cleaner header.
SidebarWallhavenTab {
    initialProvider: "motionbgs"
    liveMode: true
}
