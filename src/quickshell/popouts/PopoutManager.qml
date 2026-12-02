import QtQuick
import Quickshell
import "../"

Item {
    id: root

    component DeferredPopout: Item {
        id: holder
        property bool requested: false
        property string sourceUrl: ""
        property bool loadedOnce: false

        onRequestedChanged: {
            if (requested && !loadedOnce) {
                loadedOnce = true;
            }
        }

        Loader {
            id: ldr
            source: holder.loadedOnce ? holder.sourceUrl : ""
        }
    }

    DeferredPopout {
        requested: OsdController.isVisible
        sourceUrl: "Osd.qml"
    }
    DeferredPopout {
        requested: AirPodsController.isVisible
        sourceUrl: "AirPodsPopup.qml"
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
