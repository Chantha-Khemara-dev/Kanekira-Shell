pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.services.deferred
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.waffle.looks
import qs.modules.waffle.settings

WSettingsPage {
    id: root
    settingsPageIndex: 9
    pageTitle: Translation.tr("Shortcuts")
    pageIcon: "keyboard"
    pageDescription: CompositorService.isHyprland
        ? Translation.tr("Keyboard shortcuts from Hyprland config")
        : Translation.tr("Keyboard shortcuts from Niri config")
    
    readonly property var hyprlandKeybinds: ({
        children: [
            {
                name: "Shell & UI Mode",
                children: [{
                    keybinds: [
                        { mods: ["Super", "Shift"], key: "W", comment: "Toggle 2-Mode UI (Windows 11 <-> Normal)" },
                        { mods: ["Super"], key: "Space", comment: "Open Start Menu / App Launcher" },
                        { mods: ["Super"], key: "Tab", comment: "Open Task View / Overview" },
                        { mods: ["Alt"], key: "Tab", comment: "Switch open windows" },
                        { mods: ["Super", "Alt"], key: "N", comment: "Open Action Center / Quick Settings" },
                        { mods: ["Super"], key: "N", comment: "Open Notification Center" },
                        { mods: ["Super"], key: "V", comment: "Open Clipboard History" },
                        { mods: ["Super"], key: "I", comment: "Open Settings" },
                        { mods: ["Super"], key: "X", comment: "Open Session / Power Menu" },
                        { mods: ["Super", "Alt"], key: "L", comment: "Lock Screen" },
                        { mods: ["Ctrl", "Alt"], key: "T", comment: "Wallpaper Picker" },
                        { mods: ["Super", "Shift"], key: "R", comment: "Reload Shell" }
                    ]
                }]
            },
            {
                name: "Screenshots & Capture",
                children: [{
                    keybinds: [
                        { mods: ["Super", "Shift"], key: "S", comment: "Region Screenshot" },
                        { mods: ["Super"], key: "Print", comment: "Fullscreen Screenshot" },
                        { mods: ["Super", "Shift"], key: "X", comment: "OCR Text Capture" },
                        { mods: ["Super", "Shift"], key: "E", comment: "Snip Menu / Edit" },
                        { mods: ["Super", "Ctrl"], key: "P", comment: "Color Picker (Hyprpicker)" }
                    ]
                }]
            },
            {
                name: "Applications",
                children: [{
                    keybinds: [
                        { mods: ["Super"], key: "Return", comment: "Open Terminal (Kitty)" },
                        { mods: ["Super"], key: "E", comment: "Open File Manager (Nautilus)" },
                        { mods: ["Super"], key: "W", comment: "Open Web Browser" },
                        { mods: ["Super"], key: "T", comment: "Open Telegram" },
                        { mods: ["Ctrl", "Shift"], key: "Escape", comment: "Open Mission Center" }
                    ]
                }]
            }
        ]
    })

    readonly property var keybinds: CompositorService.isHyprland
        ? root.hyprlandKeybinds
        : (CompositorService.isNiri ? NiriKeybinds.keybinds : null)
    readonly property var categories: keybinds?.children ?? []
    
    property var keySubstitutions: ({
        "Super": "󰖳", "Slash": "/", "Return": "↵", "Escape": "Esc",
        "Comma": ",", "Period": ".", "BracketLeft": "[", "BracketRight": "]",
        "Left": "←", "Right": "→", "Up": "↑", "Down": "↓",
        "Page_Up": "PgUp", "Page_Down": "PgDn", "Home": "Home", "End": "End"
    })
    
    // Status card
    WSettingsCard {
        visible: CompositorService.isHyprland || CompositorService.isNiri
        
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            
            FluentIcon {
                icon: (CompositorService.isHyprland || NiriKeybinds.loaded) ? "checkmark" : "info"
                implicitSize: 20
                color: (CompositorService.isHyprland || NiriKeybinds.loaded) ? Looks.colors.accent : Looks.colors.subfg
            }
            
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                
                WText {
                    text: CompositorService.isHyprland
                        ? Translation.tr("Keybinds loaded from Hyprland config")
                        : (NiriKeybinds.loaded ? Translation.tr("Keybinds loaded from config") : Translation.tr("Using default keybinds"))
                    font.pixelSize: Looks.font.pixelSize.normal
                }
                
                WText {
                    visible: CompositorService.isHyprland || NiriKeybinds.loaded
                    text: CompositorService.isHyprland ? "~/.config/hypr/config/keybinds.lua" : NiriKeybinds.configPath
                    font.pixelSize: Looks.font.pixelSize.small
                    color: Looks.colors.subfg
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                }
            }
        }
    }
    
    // Categories
    Repeater {
        model: root.categories
        
        delegate: WSettingsCard {
            id: categoryCard
            required property var modelData
            required property int index
            
            readonly property var categoryKeybinds: modelData.children?.[0]?.keybinds ?? []
            
            title: root.displayCategoryName(modelData.name)
            icon: root.getCategoryIcon(modelData.name)
            
            // Register each keybind for search
            Repeater {
                model: categoryCard.categoryKeybinds
                
                delegate: WKeybindRow {
                    required property var modelData
                    required property int index
                    
                    Layout.fillWidth: true
                    mods: modelData.mods ?? []
                    keyName: modelData.key ?? ""
                    action: modelData.comment ?? ""
                    keySubstitutions: root.keySubstitutions
                    
                    // Search registration
                    settingsPageIndex: root.settingsPageIndex
                    settingsPageName: root.pageTitle
                    settingsSection: root.displayCategoryName(categoryCard.modelData.name)
                }
            }
        }
    }

    function displayCategoryName(name: string): string {
        if (name === "ii Shell")
            return Translation.tr("iNiR Shell")
        return name
    }
    
    function getCategoryIcon(name: string): string {
        const icons = {
            "System": "power",
            "ii Shell": "wand",
            "Window Switcher": "arrow-sync",
            "Screenshots": "screenshot",
            "Applications": "apps",
            "Window Management": "desktop",
            "Focus": "arrow-enter-left",
            "Move Windows": "arrow-right",
            "Workspaces": "apps",
            "Media": "speaker-2-filled",
            "Brightness": "weather-sunny",
            "Other": "options"
        }
        return icons[name] ?? "keyboard"
    }
}
