import QtQuick
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property string widgetId: ""
    readonly property bool inputPassthrough: true
    readonly property Item inputItem: hitArea
    property int snakeLength: 48
    property real snakeSpeed: 1
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    // Same minimum in the redactor preview and on the desktop: differing
    // values made the desktop clamp a redactor-sized snake back up to
    // half-screen, so the enlarged/shrunk size never matched.
    property real minWidth: 50
    property real minHeight: 50
    property real maxWidth: 99999
    property real maxHeight: 99999
    property real minAspect: 0
    property real maxAspect: 99999

    Item {
        id: hitArea
        readonly property real pad: 60
    }

    Snake {
        id: snake
        anchors.fill: parent
        running: root.visible
        simKey: root.previewMode || root.widgetId === "" ? "" : "widget-" + root.widgetId
        segments: root.snakeLength
        speed: root.snakeSpeed
        // Scale the snake body proportionally with the box size (360px
        // box = unit 1) instead of capping at 1: enlarging the widget —
        // up to full-screen — must enlarge the snake with it, identically
        // in the redactor preview and on the desktop.
        unit: Math.max(0.05, Math.min(root.width, root.height) / 360)
        color: Festive.onFor("widgets") ? Festive.green : ThemeBackend.primary
        shadowStrength: (0.299 * ThemeBackend.base.r + 0.587 * ThemeBackend.base.g + 0.114 * ThemeBackend.base.b) < 0.5 ? 0.56 : 0.36

        onSnakeRectChanged: {
            const r = snake.snakeRect;
            if (r.x >= hitArea.x && r.y >= hitArea.y && r.x + r.width <= hitArea.x + hitArea.width && r.y + r.height <= hitArea.y + hitArea.height) return;
            hitArea.x = r.x - hitArea.pad;
            hitArea.y = r.y - hitArea.pad;
            hitArea.width = r.width + hitArea.pad * 2;
            hitArea.height = r.height + hitArea.pad * 2;
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        z: 5
        enabled: false
        sourceComponent: Component {
            SnakeChristmasDecor {
                snakeItem: snake
                snakeRect: snake.snakeRect
                unit: snake.unit
                running: root.christmasRunning
            }
        }
    }
}
