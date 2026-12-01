pragma ComponentBehavior: Bound
import QtQuick
import Qt.labs.qmlmodels
import "clock"
import "controllerTest"
import "crosshair"
import "discord"
import "floatingImage"
import "fpsLimiter"
import "gamePerformance"
import "network"
import "notes"
import "notifications"
import "recorder"
import "resources"
import "timer"
import "volumeMixer"

DelegateChooser {
    id: root
    role: "identifier"

    DelegateChoice { roleValue: "crosshair"; Crosshair {} }
    DelegateChoice { roleValue: "floatingImage"; FloatingImage {} }
    DelegateChoice { roleValue: "fpsLimiter"; FpsLimiter {} }
    DelegateChoice { roleValue: "recorder"; Recorder {} }
    DelegateChoice { roleValue: "resources"; Resources {} }
    DelegateChoice { roleValue: "gamePerformance"; GamePerformance {} }
    DelegateChoice { roleValue: "notes"; Notes {} }
    DelegateChoice { roleValue: "discord"; Discord {} }
    DelegateChoice { roleValue: "volumeMixer"; VolumeMixer {} }
    DelegateChoice { roleValue: "notifications"; Notifications {} }
    DelegateChoice { roleValue: "clock"; Clock {} }
    DelegateChoice { roleValue: "timer"; TimerTool {} }
    DelegateChoice { roleValue: "network"; Network {} }
    DelegateChoice { roleValue: "controllerTest"; ControllerTest {} }
}
