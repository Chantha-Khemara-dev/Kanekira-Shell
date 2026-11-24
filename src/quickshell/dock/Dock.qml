import QtQuick
import Quickshell

Variants {
    model: Quickshell.screens

    delegate: Component {
        Scope {
            id: dockScope
            required property var modelData

            Loader {
                active: dockPanel.isEffectivelyExclusive
                sourceComponent: DockExclusionWindow {
                    modelData: dockScope.modelData
                    dockWindow: dockPanel
                }
            }

            DockWindow {
                id: dockPanel
                modelData: dockScope.modelData
            }
        }
    }
}
