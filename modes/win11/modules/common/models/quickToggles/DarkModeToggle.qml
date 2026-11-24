import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Dark Mode")
    statusText: MaterialThemeLoader.targetDarkMode ? Translation.tr("Dark") : Translation.tr("Light")

    toggled: MaterialThemeLoader.targetDarkMode
    icon: "contrast"
    
    mainAction: () => {
        MaterialThemeLoader.setDarkMode(!MaterialThemeLoader.targetDarkMode)
    }

    tooltipText: Translation.tr("Dark Mode")
}
