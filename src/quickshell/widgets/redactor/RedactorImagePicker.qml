import QtQuick
import "../../"
import ".."
import "../../reusables"

Loader {
    id: imagePickerLoader
    required property var host
    required property var redactorMode
    required property var redactorWindow

    function s(val) { return Scaler.s(val); }

    anchors.fill: parent
    z: 300000
    active: false
    sourceComponent: ImagePicker {
        rootObj: redactorMode
        allowFolderSelect: true
        property string targetWidgetType: "image"
        property int targetWidgetIndex: -1
        property string targetWidgetId: ""
        videoOnly: targetWidgetType === "video"

        onImageSelected: (filePath, fileName) => {
            let model = redactorMode.activeWidgetsModel;
            if (targetWidgetIndex >= 0 && targetWidgetId !== "") {
                if (model) {
                    for (let i = 0; i < model.count; i++) {
                        if (String(model.get(i).wId) === targetWidgetId) {
                            model.setProperty(i, "wImagePath", filePath);
                            break;
                        }
                    }
                }
                WidgetSync.setImagePath(redactorWindow.safeMonitorName, targetWidgetId, filePath);
                targetWidgetIndex = -1;
                targetWidgetId = "";
            } else if (filePath !== "") {
                let typeKey = targetWidgetType || "image";
                let defVar = WidgetRegistry.defaultVariant(typeKey);
                let def = WidgetRegistry.defaultSize(typeKey, defVar);
                let defW = def.w;
                let defH = def.h;
                let spawnX = Math.max(0, (redactorMode.safeWidth - s(defW)) / 2);
                let spawnY = Math.max(0, (redactorMode.safeHeight - s(defH)) / 2);
                let newId = "w_" + Date.now() + "_" + Math.floor(Math.random() * 1000);

                if (redactorMode.gridEnabled) {
                    let snapped = redactorMode.snapBoxToGrid(null, spawnX, spawnY, defW, defH);
                    spawnX = snapped.x;
                    spawnY = snapped.y;
                    defW = snapped.w;
                    defH = snapped.h;
                }

                if (model) {
                    model.append({
                        "wType": typeKey,
                        "wVariant": defVar,
                        "wX": spawnX,
                        "wY": spawnY,
                        "wWidth": defW,
                        "wHeight": defH,
                        "wOpacity": 1.0,
                        "wRotation": 0,
                        "wImagePath": filePath,
                        "wId": newId
                    });
                }

                redactorMode.topZ += 1;
                redactorMode.selectedId = newId;
                host.targetSelectedWidgetId = newId;
                WidgetSync.addWidget(redactorWindow.safeMonitorName, newId, typeKey, spawnX, spawnY, defW, defH, 1.0, filePath, 0, defVar);
                WidgetSync.bringToFront(redactorWindow.safeMonitorName, newId);
                redactorMode.updateToolbarObscured();
            }
        }
    }
}
