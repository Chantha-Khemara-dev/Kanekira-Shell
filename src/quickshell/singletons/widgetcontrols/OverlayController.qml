pragma Singleton
import QtQuick

Item {
    id: root
    property bool isVisible: false

    function toggle(): void { isVisible = !isVisible; }
    function show(): void { isVisible = true; }
    function hide(): void { isVisible = false; }
}
