import QtQuick
import QtQuick.Layouts
import "../../"
import ".."

Item {
    id: settingLoader

    required property var modelData
    required property var ownerProxy
    required property var faceLoader
    required property var ownerRedactor
    required property Component defaultComponent
    Layout.alignment: Qt.AlignVCenter

    // Custom/icon settings rendered bare in the sheet Flow (a lone
    // "30/min" dropdown, a Wave/Circle switch with no caption) looked
    // unstyled and unexplained. Show the setting's name as a small
    // caption above its control, styled like the sheet's other labels.
    // Typed number/toggle controls already carry their own label.
    readonly property string labelText: {
        if (!modelData || modelData.type === "number" || modelData.type === "toggle") return "";
        let s = modelData.name || modelData.label || "";
        if (s) return s;
        let id = String(modelData.id || "");
        return id !== "" ? id.replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase()) : "";
    }
    readonly property bool showLabel: labelText !== ""

    implicitWidth: labelCol.implicitWidth
    implicitHeight: labelCol.implicitHeight

    readonly property var currentSetting: modelData
    readonly property var currentProxy: ownerProxy
    readonly property var currentModel: (ownerRedactor.activeWidgetsModel && ownerProxy.wIndex >= 0 && ownerProxy.wIndex < ownerRedactor.activeWidgetsModel.count) ? ownerRedactor.activeWidgetsModel.get(ownerProxy.wIndex) : null
    readonly property var currentFace: faceLoader.item

    ColumnLayout {
        id: labelCol
        anchors.fill: parent
        spacing: Scaler.s(4)

        Text {
            visible: settingLoader.showLabel
            text: settingLoader.labelText
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(10)
            font.bold: true
            color: ThemeBackend.subtext0
            Layout.alignment: Qt.AlignLeft
        }

        Loader {
            id: innerLoader
            Layout.alignment: Qt.AlignHCenter

            sourceComponent: {
                if (modelData.component) return modelData.component;
                if (modelData.sourceComponent) return modelData.sourceComponent;
                if (modelData.source || modelData.file) return null;
                // Typed settings without a custom component still need a real,
                // styled, clickable control — falling back to the icon-button
                // default rendered them as blank squares (no icon, no value).
                if (modelData.type === "number") return settingLoader.numberSettingComponent;
                if (modelData.type === "toggle") return settingLoader.toggleSettingComponent;
                return defaultComponent;
            }
            source: {
                if (modelData.component || modelData.sourceComponent) return "";
                if (modelData.source) return Qt.resolvedUrl(modelData.source);
                if (modelData.file) return Qt.resolvedUrl(modelData.file);
                return "";
            }

            onLoaded: settingLoader.setupControl()
        }
    }

    function setupControl() {
        let control = innerLoader.item;
        if (!control) return;
        try { if (control.settingData !== undefined) control.settingData = currentSetting; } catch (e) {}
        try { if (control.typeData !== undefined) control.typeData = WidgetRegistry.types[ownerProxy.wType]; } catch (e) {}
        try { if (control.redactor !== undefined) control.redactor = ownerRedactor; } catch (e) {}
        try { if (control.proxy !== undefined) control.proxy = currentProxy; } catch (e) {}
        try { if (control.widgetProxy !== undefined) control.widgetProxy = currentProxy; } catch (e) {}
        try { if (control.widgetData !== undefined) control.widgetData = currentModel; } catch (e) {}
        try { if (control.item !== undefined) control.item = currentFace; } catch (e) {}
        try { if (control.widget !== undefined) control.widget = currentFace || currentProxy; } catch (e) {}
        try { if (control.targetWidget !== undefined) control.targetWidget = currentFace || currentProxy; } catch (e) {}
        try { if (control.activeWidgetsModel !== undefined) control.activeWidgetsModel = ownerRedactor.activeWidgetsModel; } catch (e) {}
    }

    Connections {
        target: faceLoader
        function onItemChanged() {
            settingLoader.setupControl();
        }
    }

    Connections {
        target: ownerProxy
        function onWIndexChanged() {
            settingLoader.setupControl();
        }
        function onWVariantChanged() {
            settingLoader.setupControl();
        }
    }

    // ── Default control for type:"number" settings ──
    // Label + stepper (− value +), styled like the sheet's other rows.
    // Value is read live from the model row / face item and written back
    // through setWidgetProperty (model + preview + desktop sync).
    property Component numberSettingComponent: Component {
        Rectangle {
            id: numRoot

            property var settingData: null
            property var proxy: null
            property var redactor: null

            readonly property string propName: settingData ? (settingData.property || settingData.id || "") : ""
            readonly property real stepVal: settingData && settingData.step ? Number(settingData.step) : 1
            readonly property real minVal: settingData && settingData.min !== undefined ? Number(settingData.min) : -99999
            readonly property real maxVal: settingData && settingData.max !== undefined ? Number(settingData.max) : 99999
            readonly property int decimals: settingData && settingData.decimals !== undefined ? Number(settingData.decimals) : 0
            readonly property real currentVal: {
                let r = numRoot.rawValue();
                let n = Number(r);
                return isNaN(n) ? 0 : n;
            }
            readonly property string labelText: {
                if (!settingData) return "";
                let s = settingData.name || settingData.label || "";
                if (s) return s;
                return String(settingData.id || "").replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase());
            }

            function rawValue() {
                if (!settingData || !propName) return undefined;
                if (proxy && proxy.model && proxy.model[propName] !== undefined) return proxy.model[propName];
                let f = proxy && proxy.preview ? proxy.preview.item : null;
                if (f && f[propName] !== undefined) return f[propName];
                return settingData.defaultValue;
            }

            function applyVal(dir) {
                if (!proxy || !redactor || !propName) return;
                let f = Math.pow(10, decimals);
                let v = Math.max(minVal, Math.min(maxVal, currentVal + dir * stepVal));
                v = Math.round(v * f) / f;
                redactor.setWidgetProperty(propName, v, proxy.wId);
            }

            implicitWidth: numRow.implicitWidth + Scaler.s(20)
            implicitHeight: Scaler.s(28)
            radius: Scaler.s(9)
            color: Qt.rgba(1, 1, 1, 0.08)

            RowLayout {
                id: numRow
                anchors.centerIn: parent
                spacing: Scaler.s(6)

                Text {
                    visible: numRoot.labelText !== ""
                    text: numRoot.labelText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11)
                    font.bold: true
                    color: ThemeBackend.subtext0
                }

                Rectangle {
                    width: Scaler.s(22)
                    height: Scaler.s(22)
                    radius: Scaler.s(7)
                    opacity: numRoot.currentVal <= numRoot.minVal ? 0.4 : 1.0
                    color: minusMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

                    Text {
                        anchors.centerIn: parent
                        text: "−"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Scaler.s(14)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                    MouseArea {
                        id: minusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: numRoot.applyVal(-1)
                    }
                }

                Text {
                    text: numRoot.currentVal.toFixed(numRoot.decimals) + (numRoot.settingData && numRoot.settingData.suffix ? numRoot.settingData.suffix : "")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11)
                    font.bold: true
                    color: ThemeBackend.text
                }

                Rectangle {
                    width: Scaler.s(22)
                    height: Scaler.s(22)
                    radius: Scaler.s(7)
                    opacity: numRoot.currentVal >= numRoot.maxVal ? 0.4 : 1.0
                    color: plusMa.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.10)

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Scaler.s(14)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                    MouseArea {
                        id: plusMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: numRoot.applyVal(1)
                    }
                }
            }
        }
    }

    // ── Default control for type:"toggle" settings ──
    // Label + switch; the whole row toggles and syncs like numbers do.
    property Component toggleSettingComponent: Component {
        Rectangle {
            id: togRoot

            property var settingData: null
            property var proxy: null
            property var redactor: null

            readonly property string propName: settingData ? (settingData.property || settingData.id || "") : ""
            readonly property bool currentOn: {
                let r = togRoot.rawValue();
                return r === true || r === 1 || r === "true";
            }
            readonly property string labelText: {
                if (!settingData) return "";
                let s = settingData.label || settingData.name || "";
                if (s) return s;
                return String(settingData.id || "").replace(/([a-z0-9])([A-Z])/g, "$1 $2").replace(/^./, c => c.toUpperCase());
            }

            function rawValue() {
                if (!settingData || !propName) return undefined;
                if (proxy && proxy.model && proxy.model[propName] !== undefined) return proxy.model[propName];
                let f = proxy && proxy.preview ? proxy.preview.item : null;
                if (f && f[propName] !== undefined) return f[propName];
                return settingData.defaultValue;
            }

            function toggleIt() {
                if (!proxy || !redactor || !propName) return;
                redactor.setWidgetProperty(propName, !currentOn, proxy.wId);
            }

            implicitWidth: togRow.implicitWidth + Scaler.s(20)
            implicitHeight: Scaler.s(28)
            radius: Scaler.s(9)
            color: togMa.containsMouse ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.08)

            RowLayout {
                id: togRow
                anchors.centerIn: parent
                spacing: Scaler.s(8)

                Text {
                    visible: togRoot.labelText !== ""
                    text: togRoot.labelText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11)
                    font.bold: true
                    color: ThemeBackend.text
                }

                Rectangle {
                    width: Scaler.s(34)
                    height: Scaler.s(19)
                    radius: height / 2
                    color: togRoot.currentOn ? ThemeBackend.blue : Qt.rgba(1, 1, 1, 0.16)

                    Rectangle {
                        width: Scaler.s(15)
                        height: Scaler.s(15)
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        x: togRoot.currentOn ? parent.width - width - Scaler.s(2) : Scaler.s(2)
                        color: ThemeBackend.text
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }
                }
            }

            MouseArea {
                id: togMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: togRoot.toggleIt()
            }
        }
    }
}
