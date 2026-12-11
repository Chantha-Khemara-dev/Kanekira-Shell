pragma Singleton
import QtQuick
import Quickshell
import "../"

QtObject {
    id: registry

    // Neo-Brutalism (Soft Brutal) shared design tokens
    readonly property var brutalTheme: ({
        borderWidth: 2,
        borderColor: "#18181b",
        shadowColor: "#18181b",
        shadowOffsetX: 3,
        shadowOffsetY: 3,
        radius: 8,
        pillRadius: 999,
        surface: "#fdf6ee",
        surfaceAlt: "#ffffff",
        text: "#18181b",
        mutedText: "#4b4b55",
        colors: {
            primary: "#ff6b6b",
            secondary: "#a370f7",
            accent: "#4ecdc4",
            yellow: "#fee440",
            peach: "#f4b998",
            blue: "#7da6e8",
            pink: "#f5989d",
            cream: "#fdf6ee"
        },
        moduleColors: {
            "left": "#f4b998",
            "workspaces": "#7da6e8",
            "focus": "#fdf6ee",
            "media": "#f5989d",
            "tray": "#fdf6ee",
            "timedate": "#fee440",
            "weather": "#4ecdc4",
            "sysmon": "#a370f7",
            "kb": "#fdf6ee",
            "wifi": "#7da6e8",
            "bt": "#a370f7",
            "vol": "#f4b998",
            "mic": "#ff6b6b",
            "bri": "#fee440",
            "bat": "#4ecdc4"
        }
    })

    readonly property var brutalDescriptions: ({
        "left": "Sticker-book action buttons with thick outlines and hard shadows",
        "workspaces": "Sticker-book number keys with bold borders and hard shadows",
        "focus": "Framed window title capsule with solid offset shadow",
        "media": "Retro card media player with thick border and hard shadow",
        "tray": "Sticker-style tray icons inside a bold framed container",
        "timedate": "High-contrast clock badge with thick outline and drop shadow",
        "weather": "Soft pastel weather chip with solid black shadow",
        "sysmon": "Chunky framed system meters with bold outlines",
        "kb": "Tactile keycap-style layout badge with hard shadow",
        "wifi": "Bold outlined network pill with pastel accent",
        "bt": "Framed Bluetooth badge with solid offset shadow",
        "vol": "Chunky volume button with thick border and press effect",
        "mic": "Bold outlined microphone pill with hard shadow",
        "bri": "High-contrast brightness button with solid shadow",
        "bat": "Sticker-style battery bar with thick outline and shadow"
    })

    function normalizeId(id) {
        if (!id) return "";
        let s = String(id).toLowerCase().trim();
        if (s === "timedate" || s === "time" || s === "clock") return "timedate";
        if (s === "info" || s === "indicator" || s === "indicators" || s === "record") return "info";
        if (s === "volume" || s === "vol") return "vol";
        if (s === "brightness" || s === "bright" || s === "bri") return "bri";
        if (s === "battery" || s === "bat") return "bat";
        if (s === "visualizer" || s === "viswidget" || s === "vis") return "vis";
        if (s === "top" || s === "left") return "left";
        return s;
    }

    property var types: ({
        "left": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.actions", "Menu") : "Menu",
            icon: "󰍜",
            defaultVariant: "button",
            styleKey: "menuStyle",
            face: "faces/left/LeftFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.button", "Interactive icon buttons with background") : "Interactive icon buttons with background",
                    icon: "󰍜",
                    face: "faces/left/LeftFace.qml"
                },
                "icon": {
                    id: "icon",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.name.icon", "Icon") : "Icon",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.icon", "Clean icons without background") : "Clean icons without background",
                    icon: "󰍜",
                    face: "faces/left/LeftFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.menu.style.christmas", "Hanging ornament buttons with a Santa hat") : "Hanging ornament buttons with a Santa hat",
                    icon: "󰍜",
                    face: "faces/left/LeftFace.qml"
                }
            }
        },
        "workspaces": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.name", "Workspaces") : "Workspaces",
            icon: "󰮯",
            defaultVariant: "pills",
            styleKey: "workspacesStyle",
            accent: "mauve",
            face: "faces/workspaces/WorkspacesFace.qml",
            variants: {
                "pills": {
                    id: "pills",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.pills", "Pills") : "Pills",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.pills", "Minimal pill indicators") : "Minimal pill indicators",
                    icon: "󰮯",
                    face: "faces/workspaces/PillsFace.qml"
                },
                "numbers": {
                    id: "numbers",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.numbers", "Numbers") : "Numbers",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.numbers", "Numbered indices") : "Numbered indices",
                    icon: "󰎦",
                    face: "faces/workspaces/NumbersFace.qml"
                },
                "pacman": {
                    id: "pacman",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.pacman", "Pacman") : "Pacman",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.pacman", "Animated arcade dots") : "Animated arcade dots",
                    icon: "󰮯",
                    face: "faces/workspaces/PacmanFace.qml"
                },
                "morph": {
                    id: "morph",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.morph", "Morph") : "Morph",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.morph", "Expressive morphing shapes") : "Expressive morphing shapes",
                    icon: "󰠱",
                    face: "faces/workspaces/MorphFace.qml"
                },
                "trace": {
                    id: "trace",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.trace", "Trace") : "Trace",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.trace", "Connected nodes with traveling pulse") : "Connected nodes with traveling pulse",
                    icon: "󰌗",
                    face: "faces/workspaces/TraceFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.christmas", "Garland of glowing Christmas bulbs") : "Garland of glowing Christmas bulbs",
                    icon: "󰮯",
                    face: "faces/workspaces/ChristmasFace.qml"
                },
                "christmas-2": {
                    id: "christmas-2",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.christmas_2", "Christmas gifts") : "Christmas gifts",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.christmas_2", "Wrapped gifts that open on the active workspace") : "Wrapped gifts that open on the active workspace",
                    icon: "󰜝",
                    face: "faces/workspaces/ChristmasGiftsFace.qml"
                },
                "brutal": {
                    id: "brutal",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.name.brutal", "Neo-Brutal") : "Neo-Brutal",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.workspaces.style.brutal", "Sticker-book number keys with bold borders and hard shadows") : "Sticker-book number keys with bold borders and hard shadows",
                    icon: "󰘸",
                    face: "faces/workspaces/BrutalFace.qml"
                }
            }
        },
        "focus": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.focus", "Focus") : "Focus",
            icon: "󰈈",
            defaultVariant: "default",
            styleKey: "focusStyle",
            accent: "teal",
            z: 1,
            aliases: [],
            groupable: true,
            defaultZone: "left",
            expandGroupCross: true,
            face: "faces/focus/FocusFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.focus.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.focus.style.default", "Star icon button with the active window title") : "Star icon button with the active window title",
                    icon: "󰈈",
                    face: "faces/focus/FocusFace.qml"
                },
                "prism": {
                    id: "prism",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.focus.style.name.prism", "Prism") : "Prism",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.focus.style.prism", "Dichroic glass capsule with spectral caustics and a refraction sweep") : "Dichroic glass capsule with spectral caustics and a refraction sweep",
                    icon: "󰆤",
                    face: "faces/focus/FocusFace.qml"
                }
            }
        },
        "dock": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.dock", "Dock") : "Dock",
            icon: "󰀻",
            defaultVariant: "default",
            styleKey: "",
            accent: "mauve",
            z: 1,
            aliases: ["bardock", "bar-dock", "bar_dock"],
            groupable: true,
            defaultZone: "center",
            expandGroupCross: true,
            face: "faces/dock/BarDockFace.qml"
        },
        "media": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.media", "Media") : "Media",
            icon: "󰎈",
            defaultVariant: "default",
            styleKey: "mediaStyle",
            face: "faces/media/MediaFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.media.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.media.style.default", "Album thumbnail on a plain background") : "Album thumbnail on a plain background",
                    icon: "󰎈",
                    face: "faces/media/MediaFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.media.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.media.style.christmas", "Snowy player with a garland and falling snow") : "Snowy player with a garland and falling snow",
                    icon: "󰎈",
                    face: "faces/media/MediaFace.qml"
                }
            }
        },
        "vis": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.vis", "Visualizer") : "Visualizer",
            icon: "󰝚",
            defaultVariant: "default",
            accent: "mauve",
            face: "faces/vis/VisFace.qml"
        },
        "tray": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.tray", "System Tray") : "System Tray",
            icon: "󱊞",
            defaultVariant: "default",
            styleKey: "trayStyle",
            accent: "mauve",
            face: "faces/tray/TrayFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.tray.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.tray.style.default", "Clean row of system tray icons") : "Clean row of system tray icons",
                    icon: "󱊞",
                    face: "faces/tray/TrayFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.tray.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.tray.style.christmas", "Each app gets its own festive decoration") : "Each app gets its own festive decoration",
                    icon: "󰜝",
                    face: "faces/tray/TrayFace.qml"
                }
            }
        },
        "timedate": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.name", "Time & Date") : "Time & Date",
            icon: "󰃰",
            defaultVariant: "classic",
            styleKey: "timeStyle",
            face: "faces/timedate/TimeDateFace.qml",
            variants: {
                "classic": {
                    id: "classic",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.name.classic", "Classic") : "Classic",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.classic", "Clean stacked time and date") : "Clean stacked time and date",
                    icon: "󰥔",
                    face: "faces/timedate/ClassicFace.qml"
                },
                "material": {
                    id: "material",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.name.material", "Material") : "Material",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.material", "Diagonal bold accent numbers") : "Diagonal bold accent numbers",
                    icon: "󰸗",
                    face: "faces/timedate/MaterialFace.qml"
                },
                "badge": {
                    id: "badge",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.name.badge", "Badge") : "Badge",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.badge", "Pill-capsule segmented cards") : "Pill-capsule segmented cards",
                    icon: "󰃰",
                    face: "faces/timedate/BadgeFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.timedate.style.christmas", "Festive holiday clock") : "Festive holiday clock",
                    icon: "󰃰",
                    face: "faces/timedate/ChristmasFace.qml"
                },
                "brutal": {
                    id: "brutal",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.timedate.style.name.brutal", "Neo-Brutal") : "Neo-Brutal",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.timedate.style.brutal", "Segmented clock and date badge with bold border and hard shadow") : "Segmented clock and date badge with bold border and hard shadow",
                    icon: "󰘸",
                    face: "faces/timedate/BrutalFace.qml"
                }
            }
        },
"info": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.info", "Info") : "Info",
            icon: "󰋼",
            defaultVariant: "default",
            styleKey: "infoStyle",
            face: "faces/info/InfoFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.info.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.info.style.default", "Clean recording and timer indicators") : "Clean recording and timer indicators",
                    icon: "󰋼",
                    face: "faces/info/InfoFace.qml"
                }
            }
        },
        "weather": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.weather", "Weather") : "Weather",
            icon: "󰖐",
            defaultVariant: "default",
            styleKey: "weatherStyle",
            face: "faces/weather/WeatherFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.weather.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.weather.style.default", "Gradient temperature chip") : "Gradient temperature chip",
                    icon: "󰖐",
                    face: "faces/weather/WeatherFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.weather.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.weather.style.christmas", "Frosted temperature with snowfall and a Santa hat") : "Frosted temperature with snowfall and a Santa hat",
                    icon: "󰼶",
                    face: "faces/weather/WeatherFace.qml"
                }
            }
        },
        "sysmon": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.sysmon", "System Monitor") : "System Monitor",
            icon: "󰍛",
            defaultVariant: "default",
            styleKey: "sysmonStyle",
            accent: "blue",
            face: "faces/sysmon/SysMonFace.qml",
            variants: {
                "default": {
                    id: "default",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.sysmon.style.name.default", "Default") : "Default",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.sysmon.style.default", "Stacked icon meters") : "Stacked icon meters",
                    icon: "󰍛",
                    face: "faces/sysmon/SysMonFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.sysmon.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.sysmon.style.christmas", "Glowing ornament baubles for each metric") : "Glowing ornament baubles for each metric",
                    icon: "󰍛",
                    face: "faces/sysmon/SysMonFace.qml"
                }
            }
        },
        "kb": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.keyboard", "Keyboard") : "Keyboard",
            icon: "󰌌",
            defaultVariant: "button",
            styleKey: "kbStyle",
            face: "faces/kb/KbFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.kb.style.christmas", "Festive pill with holly and snow") : "Festive pill with holly and snow",
                    icon: "󰌌",
                    face: "faces/kb/KbFace.qml"
                }
            }
        },
        "wifi": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.network", "Network") : "Network",
            icon: "󰤨",
            defaultVariant: "button",
            styleKey: "wifiStyle",
            accent: "blue",
            face: "faces/wifi/WifiFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.wifi.style.christmas", "Festive pill with glowing bulbs and snow") : "Festive pill with glowing bulbs and snow",
                    icon: "󰤨",
                    face: "faces/wifi/WifiFace.qml"
                }
            }
        },
        "bt": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.bluetooth", "Bluetooth") : "Bluetooth",
            icon: "󰂲",
            defaultVariant: "button",
            styleKey: "btStyle",
            accent: "mauve",
            face: "faces/bt/BtFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bt.style.christmas", "Festive pill with holly and snow") : "Festive pill with holly and snow",
                    icon: "󰂲",
                    face: "faces/bt/BtFace.qml"
                }
            }
        },
        "vol": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.volume", "Volume") : "Volume",
            icon: "󰕾",
            defaultVariant: "button",
            styleKey: "volStyle",
            accent: "mauve",
            face: "faces/vol/VolFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.vol.style.christmas", "Festive pill with lights and snow") : "Festive pill with lights and snow",
                    icon: "󰕾",
                    face: "faces/vol/VolFace.qml"
                }
            }
        },
        "mic": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.microphone", "Microphone") : "Microphone",
            icon: "󰍬",
            defaultVariant: "button",
            styleKey: "micStyle",
            accent: "pink",
            z: 1,
            aliases: ["microphone"],
            groupable: true,
            defaultZone: "right",
            expandGroupCross: true,
            face: "faces/mic/MicFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "circle": {
                    id: "circle",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.name.circle", "Circle") : "Circle",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.circle", "Progress ring around the microphone icon") : "Progress ring around the microphone icon",
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.mic.style.christmas", "Festive pill with a snow cap and holly") : "Festive pill with a snow cap and holly",
                    icon: "󰍬",
                    face: "faces/mic/MicFace.qml"
                }
            }
        },
        "bri": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.brightness", "Brightness") : "Brightness",
            icon: "󰃟",
            defaultVariant: "button",
            styleKey: "briStyle",
            accent: "mauve",
            face: "faces/bri/BriFace.qml",
            variants: {
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰃟",
                    face: "faces/bri/BriFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰃟",
                    face: "faces/bri/BriFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bri.style.christmas", "Festive pill with lights and snow") : "Festive pill with lights and snow",
                    icon: "󰃟",
                    face: "faces/bri/BriFace.qml"
                }
            }
        },
"bat": {
            name: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.battery", "Battery") : "Battery",
            icon: "󰁹",
            defaultVariant: "classic",
            styleKey: "batStyle",
            accent: "teal",
            face: "faces/bat/BatFace.qml",
            variants: {
                "classic": {
                    id: "classic",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.name.classic", "Classic") : "Classic",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.classic", "Pill with gradient wave fill") : "Pill with gradient wave fill",
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "minimal": {
                    id: "minimal",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.name.minimal", "Minimal") : "Minimal",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.minimal", "iOS/Android capsule with cap") : "iOS/Android capsule with cap",
                    icon: "󰂄",
                    face: "faces/bat/BatFace.qml"
                },
                "text": {
                    id: "text",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.name.text", "Text") : "Text",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.text", "Clean text and icon without background") : "Clean text and icon without background",
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "button": {
                    id: "button",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.name.button", "Button") : "Button",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.button", "Interactive button pill with background") : "Interactive button pill with background",
                    icon: "󰂄",
                    face: "faces/bat/BatFace.qml"
                },
                "pill": {
                    id: "pill",
                    name: "Solid Pill",
                    desc: "Full accent capsule that adapts to battery status",
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "outline": {
                    id: "outline",
                    name: "Outline",
                    desc: "Crisp bordered battery badge without wave fill",
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                },
                "brutal-cartridge": {
                    id: "brutal-cartridge",
                    name: "Brutal Cartridge",
                    desc: "4-cell retro cartridge meter with thick outline and hard shadow",
                    icon: "󰂄",
                    face: "faces/bat/BatFace.qml"
                },
                "brutal-volt": {
                    id: "brutal-volt",
                    name: "Brutal Volt",
                    desc: "High-contrast sticker badge with tactile keycap press",
                    icon: "󱐋",
                    face: "faces/bat/BatFace.qml"
                },
                "christmas": {
                    id: "christmas",
                    name: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.name.christmas", "Christmas") : "Christmas",
                    desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.bat.style.christmas", "Candy-striped charge bar with a Santa hat") : "Candy-striped charge bar with a Santa hat",
                    icon: "󰁹",
                    face: "faces/bat/BatFace.qml"
                }
            }
        },
    })

    function defaultAccent(moduleId) {
        let t = types[normalizeId(moduleId)];
        return (t && t.accent) ? t.accent : "";
    }

    function getModuleVariant(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t) return "default";

        let bs = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar)
            ? Config.rawSettings.bar
            : {};

        if (t.styleKey && bs[t.styleKey]) {
            return bs[t.styleKey];
        }
        return t.defaultVariant || "default";
    }

    function isBrutal(moduleId, variant) {
        let vKey = (variant !== undefined && variant !== null && variant !== "")
            ? variant
            : getModuleVariant(moduleId);
        return vKey === "brutal";
    }

    function brutalAccentColor(moduleId) {
        let norm = normalizeId(moduleId);
        return brutalTheme.moduleColors[norm] || brutalTheme.colors.cream;
    }

    function faceFile(moduleId, variant) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t) return "";

        let vKey = (variant !== undefined && variant !== null && variant !== "") ? variant : getModuleVariant(norm);
        let v = (t.variants && t.variants[vKey]) ? t.variants[vKey] : null;

        let file = t.face || (v ? v.face : "");
        return file ? Qt.resolvedUrl(file) : "";
    }

    function variantFaceFile(moduleId, variant) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t || !t.variants) return faceFile(norm, variant);
        let vKey = variant || getModuleVariant(norm);
        let v = t.variants[vKey] || t.variants[t.defaultVariant];
        if (!v || !v.face) return "";
        return Qt.resolvedUrl(v.face);
    }

    function moduleIds() {
        return Object.keys(types);
    }

    function moduleList() {
        return Object.keys(types).map(k => Object.assign({ id: k }, types[k]));
    }

    function variantList(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        if (!t || !t.variants) return [];
        let variants = Object.keys(t.variants).map(k => Object.assign({ id: k }, t.variants[k]));

        if (t.styleKey && !t.variants.ocean) {
            variants.push({
                id: "ocean",
                name: typeof I18n !== "undefined" ? I18n.t("guide.bar.style.name.ocean", "Ocean") : "Ocean",
                desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.style.ocean", "Pearl lights and flowing ocean waves") : "Pearl lights and flowing ocean waves",
                icon: "󰖌",
                face: t.face
            });
        }

        if (t.styleKey && !t.variants.brutal) {
            let brutalDesc = brutalDescriptions[norm] || "Bold outlines, hard offset shadows, and soft pastel colors";
            variants.push({
                id: "brutal",
                name: typeof I18n !== "undefined" ? I18n.t("guide.bar.style.name.brutal", "Neo-Brutal") : "Neo-Brutal",
                desc: typeof I18n !== "undefined" ? I18n.t("guide.bar.style.brutal", brutalDesc) : brutalDesc,
                icon: "󰘸",
                face: t.face
            });
        }

        return variants;
    }

    function defaultVariant(moduleId) {
        let norm = normalizeId(moduleId);
        let t = types[norm];
        return t ? (t.defaultVariant || "default") : "default";
    }

    function moduleZ(moduleId) {
        let norm = normalizeId(moduleId);
        if (norm === "timedate" || norm === "info" || norm === "weather") return 10;
        return 1;
    }

    function registerModule(moduleId, def) {
        if (!moduleId || !def) return;
        let updated = Object.assign({}, types);
        updated[moduleId] = def;
        types = updated;
    }

    function unregisterModule(moduleId) {
        if (!types[moduleId]) return;
        let updated = Object.assign({}, types);
        delete updated[moduleId];
        types = updated;
    }

    readonly property var menuItemIds: ["sidebar", "settings", "launcher", "nightlight", "caffeine", "shuffle"]

    function menuItemIcon(id) {
        if (id === "sidebar") return "󰕮";
        if (id === "settings") return "󰒓";
        if (id === "launcher") return "󰍉";
        if (id === "nightlight") return "󰖔";
        if (id === "caffeine") return "󰅶";
        if (id === "shuffle") return "󰒝";
        return "";
    }

    function menuItemsFromSettings(bs) {
        let res = [];
        if (bs && Array.isArray(bs.menuItems)) {
            res = bs.menuItems.filter((id, i, arr) => menuItemIds.indexOf(id) !== -1 && arr.indexOf(id) === i);
        } else {
            if (!bs || bs.menuShowSettings !== false) res.push("settings");
            if (!bs || bs.menuShowLauncher !== false) res.push("launcher");
            if (bs && bs.menuShowNightLight === true) res.push("nightlight");
            if (bs && bs.menuShowCaffeine === true) res.push("caffeine");
        }
        return res.length > 0 ? res : ["settings"];
    }
}