import QtQuick
import Quickshell
import "../"

Item {
    id: root

    component DeferredPopout: Item {
        id: holder
        property bool requested: false
        property string sourceUrl: ""

        onRequestedChanged: {
            if (requested) {
                unloadTimer.stop();
                ldr.source = holder.sourceUrl;
            } else if (ldr.source != "") {
                unloadTimer.restart();
            }
        }

        Timer {
            id: unloadTimer
            interval: 4000
            repeat: false
            onTriggered: {
                if (!holder.requested) {
                    ldr.source = "";
                    Qt.callLater(gc);
                }
            }
        }

        Loader {
            id: ldr
        }
    }

    DeferredPopout {
        requested: OsdController.isVisible
        sourceUrl: "Osd.qml"
    }
    DeferredPopout {
        requested: TrayMenuController.isVisible
        sourceUrl: "TrayBase.qml"
    }
    DeferredPopout {
        requested: SideMusicController.isVisible
        sourceUrl: "SideMusicPopout.qml"
    }
    DeferredPopout {
        requested: DesktopMenuController.isVisible
        sourceUrl: "DesktopMenu.qml"
    }
    DeferredPopout {
        requested: DockAppMenuController.isVisible
        sourceUrl: "DockAppMenu.qml"
    }
}
