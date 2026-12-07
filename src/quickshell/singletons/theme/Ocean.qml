pragma Singleton
import QtQuick
import Quickshell
import "../../"

Singleton {
    // Accent colors used only by modules whose selected style is Ocean.
    readonly property color base: "#06131f"
    readonly property color mantle: "#081b29"
    readonly property color crust: "#04111b"
    readonly property color surface0: "#0d2535"
    readonly property color surface1: "#12344d"
    readonly property color surface2: "#19445c"
    readonly property color overlay0: "#3b647a"
    readonly property color overlay1: "#64899a"
    readonly property color overlay2: "#92b3bf"
    readonly property color text: "#e6f6f8"
    readonly property color subtext0: "#92b3bf"
    readonly property color subtext1: "#b8d2db"
    readonly property color blue: "#6ea8fe"
    readonly property color sapphire: "#55d6e8"
    readonly property color peach: "#f0b98b"
    readonly property color green: "#56c7a3"
    readonly property color red: "#ff7a85"
    readonly property color mauve: "#8fb8ff"
    readonly property color pink: "#c4a7ff"
    readonly property color yellow: "#e8c68a"
    readonly property color maroon: "#d86d7e"
    readonly property color teal: "#55d6e8"

    readonly property color cyan: "#55d6e8"
    readonly property color highlight: Qt.alpha("#a5f3fc", 0.22)

    readonly property var palette: ({
        base: base,
        mantle: mantle,
        crust: crust,
        surface0: surface0,
        surface1: surface1,
        surface2: surface2,
        overlay0: overlay0,
        overlay1: overlay1,
        overlay2: overlay2,
        text: text,
        subtext0: subtext0,
        subtext1: subtext1,
        blue: blue,
        sapphire: sapphire,
        peach: peach,
        green: green,
        red: red,
        mauve: mauve,
        pink: pink,
        yellow: yellow,
        maroon: maroon,
        teal: teal
    })
}
