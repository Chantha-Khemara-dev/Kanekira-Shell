import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent


    property var _wHost: null
    readonly property bool hostLiquidForced: _wHost && _wHost.liquidOverride === 1
    // Look tab plate/Corners overrides from host (Background cards).
    readonly property real hostBlur: (_wHost && _wHost.widgetBlurOverride !== undefined && _wHost.widgetBlurOverride !== null) ? Number(_wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (_wHost && _wHost.widgetGlassOverride !== undefined && _wHost.widgetGlassOverride !== null) ? Number(_wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: root.hostBlur === 0 && root.hostGlass === 0 && root._wHost && root._wHost.liquidOverride === 0
    readonly property color effPlateColor: (root.hostGlass > 0 && !(root.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.surface0
    readonly property real effPlateAlpha: {
        let a = ThemeBackend.elementOpacity;
        if (root.hostGlass > 0) a = Math.max(0.10, Math.min(a, 0.58) * (1 - (root.hostGlass / 100) * 0.55));
        else if (root.hostBlur > 0) a = a * (1 - (root.hostBlur / 100) * 0.45);
        return a;
    }
    function _resolveWidgetHost() {
        var a = root.parent;
        var d = 0;
        while (a && d < 64) {
            if (a.isWidgetLiquidHost === true) { _wHost = a; return; }
            a = a.parent; d++;
        }
        _wHost = null;
    }
    Timer { interval: 1; running: true; repeat: false; onTriggered: root._resolveWidgetHost() }
    onParentChanged: root._resolveWidgetHost()
    clip: true

    property bool previewMode: false
    // Per-widget Corners from host (binding set by Widget/WidgetProxy); -1 = Auto.
    property real widgetCornerRadius: -1

    property real minWidth: 340
    property real minHeight: 160
    property real maxWidth: 820
    property real maxHeight: 500
    property real minAspect: 1.5
    property real maxAspect: 2.2

    property real baseRef: Math.min(root.height, root.width * 0.6)
    property real dynMargin: Math.max(12, baseRef * 0.09)
    property real dynSpacing: Math.max(8, baseRef * 0.05)
    property real innerHeight: Math.max(0, root.height - dynMargin * 2)

    property real iconTop: Math.max(28, Math.min(78, innerHeight * 0.36))
    property real tempHuge: Math.max(24, Math.min(64, innerHeight * 0.3))
    property real textCity: Math.max(13, Math.min(20, innerHeight * 0.105))
    property real textDesc: Math.max(11, Math.min(16, innerHeight * 0.085))
    property real textFeels: Math.max(10, Math.min(14, innerHeight * 0.085))
    property real forecastTemp: Math.max(11, Math.min(18, innerHeight * 0.085))
    property real forecastIcon: Math.max(20, Math.min(32, innerHeight * 0.15))
    property real forecastTime: Math.max(9, Math.min(13, innerHeight * 0.065))
    property int forecastCount: root.width >= 360 ? 4 : 3

    property var weatherData: Weather.data
    property bool hasLoadedOnce: Weather.isReady
    property bool isLoading: Weather.isLoading || !Weather.isReady

    property string currentHex: Weather.currentHex
    property color accentColor: (currentHex && currentHex.length === 7) ? currentHex : ThemeBackend.mauve

    property var hourlyList: []

    property real cardRadius: root.widgetCornerRadius >= 0 ? root.widgetCornerRadius : ThemeBackend.clampedBorderRadius
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible
    readonly property real christmasU: Math.max(0.55, Math.min(root.width, root.height) / 170)

    function formatHour(timeStr) {
        if (!timeStr) return "";
        let str = String(timeStr).trim();
        if (str.toLowerCase().indexOf("am") !== -1 || str.toLowerCase().indexOf("pm") !== -1) {
            return str;
        }
        let hour = 0;
        if (str.indexOf(":") !== -1) {
            hour = parseInt(str.split(":")[0], 10);
        } else {
            let num = parseInt(str, 10);
            if (!isNaN(num)) {
                hour = num >= 100 ? Math.floor(num / 100) : num;
            }
        }
        if (isNaN(hour)) return str;

        if (DateTime.is12Hour) {
            let period = hour >= 12 ? "PM" : "AM";
            let h12 = hour % 12;
            if (h12 === 0) h12 = 12;
            return h12 + period;
        }

        return (hour < 10 ? "0" + hour : hour) + ":00";
    }

    function getFeelsLike() {
        if (!weatherData) return Weather.currentTemp !== "" ? Math.round(parseFloat(Weather.currentTemp)) + "°" : "--°";
        let fl = weatherData.current_feels_like ?? weatherData.feels_like ?? weatherData.current_feelslike;
        if (fl !== undefined && fl !== null && fl !== "") {
            return Math.round(parseFloat(fl)) + "°";
        }
        if (weatherData.forecast && weatherData.forecast[0]) {
            let f0 = weatherData.forecast[0];
            if (f0.feels_like !== undefined) return Math.round(parseFloat(f0.feels_like)) + "°";
            if (f0.hourly && f0.hourly[0] && f0.hourly[0].feels_like !== undefined) {
                return Math.round(parseFloat(f0.hourly[0].feels_like)) + "°";
            }
        }
        if (Weather.currentTemp !== "") {
            return Math.round(parseFloat(Weather.currentTemp)) + "°";
        }
        return "--°";
    }

    function updateForecastData() {
        if (!weatherData || !weatherData.forecast || !Array.isArray(weatherData.forecast) || weatherData.forecast.length === 0) {
            hourlyList = [];
            return;
        }

        let allHourly = [];
        for (let d = 0; d < weatherData.forecast.length; d++) {
            if (weatherData.forecast[d] && weatherData.forecast[d].hourly) {
                allHourly = allHourly.concat(weatherData.forecast[d].hourly);
            }
        }

        if (allHourly.length === 0) {
            hourlyList = [];
            return;
        }

        let ch = DateTime.now.getHours();
        let bestIdx = 0;
        let minDiff = 999;
        for (let i = 0; i < allHourly.length; i++) {
            let timeStr = allHourly[i].time || "00:00";
            let h = parseInt(timeStr.split(":")[0], 10);
            if (isNaN(h)) {
                let n = parseInt(timeStr, 10);
                h = n >= 100 ? Math.floor(n / 100) : n;
            }
            let diff = h - ch;
            if (diff >= 0 && diff < minDiff) {
                minDiff = diff;
                bestIdx = i;
            }
        }

        if (minDiff === 999) {
            for (let i = 0; i < allHourly.length; i++) {
                let timeStr = allHourly[i].time || "00:00";
                let h = parseInt(timeStr.split(":")[0], 10);
                if (isNaN(h)) {
                    let n = parseInt(timeStr, 10);
                    h = n >= 100 ? Math.floor(n / 100) : n;
                }
                let diff = Math.abs(h - ch);
                if (diff < minDiff) {
                    minDiff = diff;
                    bestIdx = i;
                }
            }
        }

        hourlyList = allHourly.slice(bestIdx, bestIdx + 4);
    }

    onWeatherDataChanged: updateForecastData()

    Connections {
        target: DateTime
        function onHourChanged() {
            root.updateForecastData();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)
        radius: root.cardRadius
        clip: true

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            enabled: false
            sourceComponent: Component {
                Rectangle {
                    anchors.fill: parent
                    radius: root.cardRadius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.07) }
                        GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                    }
                }
            }
        }

        LoaderIcon {
            anchors.centerIn: parent
            width: Math.max(28, Math.min(56, root.baseRef * 0.3))
            height: width
            accentColor: ThemeBackend.mauve
            running: root.isLoading
            visible: root.isLoading
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.dynMargin
            spacing: root.dynSpacing
            visible: !root.isLoading

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 0

                Text {
                    text: Weather.currentIcon
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.iconTop
                    color: root.accentColor
                    Layout.alignment: Qt.AlignTop | Qt.AlignLeft
                }

                Item {
                    Layout.fillHeight: true
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignBottom | Qt.AlignLeft
                    spacing: 2

                    Text {
                        text: Weather.currentTemp !== "" ? Math.round(parseFloat(Weather.currentTemp)) + "°" : "--°"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.tempHuge
                        font.weight: Font.Black
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    Text {
                        text: I18n.t("calendar.weather.feels") + " " + root.getFeelsLike()
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.textFeels
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1.3
                spacing: 0

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop | Qt.AlignRight
                    spacing: 2

                    Text {
                        text: Location.city && Location.city !== "" ? Location.city : (root.weatherData && root.weatherData.city ? root.weatherData.city : "Unknown")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.textCity
                        font.weight: Font.Bold
                        color: ThemeBackend.text
                        horizontalAlignment: Text.AlignRight
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: root.weatherData && root.weatherData.forecast && root.weatherData.forecast[0] && root.weatherData.forecast[0].desc ? root.weatherData.forecast[0].desc : (Weather.data && Weather.data.desc ? Weather.data.desc : "")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.textDesc
                        font.weight: Font.Medium
                        color: ThemeBackend.subtext0
                        horizontalAlignment: Text.AlignRight
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                RowLayout {
                    Layout.alignment: Qt.AlignBottom | Qt.AlignRight
                    spacing: Math.max(6, root.dynSpacing * 0.9)

                    Repeater {
                        model: root.hourlyList.slice(0, root.forecastCount)
                        delegate: ColumnLayout {
                            Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom
                            spacing: 4

                            Text {
                                text: Math.round(parseFloat(modelData.temp)) + "°"
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.forecastTemp
                                font.weight: Font.Medium
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                transform: Translate { x: 2 }
                            }

                            Text {
                                text: modelData.icon
                                color: modelData.hex && modelData.hex.length === 7 ? modelData.hex : root.accentColor
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.forecastIcon
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                                transform: Translate { x: -2 }
                            }

                            Text {
                                text: root.formatHour(modelData.time)
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.forecastTime
                                font.weight: Font.Normal
                                Layout.alignment: Qt.AlignHCenter
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }
                }
            }
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            enabled: false
            z: 5
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    enabled: false

                    WidgetSnowCap {
                        u: root.christmasU
                        radius: root.cardRadius
                        seed: 711
                        showIcicles: true
                        showBottomDrift: true
                        driftScale: 0.85
                    }

                    WidgetGarland {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        u: root.christmasU
                        running: root.christmasRunning
                        inset: Math.max(root.cardRadius * 0.85, 18 * root.christmasU)
                        seed: 713
                        bulbScale: 0.7
                    }

                    WidgetSnowDrift {
                        u: root.christmasU
                        running: root.christmasRunning
                        count: 4
                        seed: 719
                        maxOpacity: 0.24
                        minFaceSize: 120
                    }

                    FestiveHolly {
                        u: Math.max(0.5, root.christmasU * 0.7)
                        leafColor: Festive.green
                        berryColor: Festive.red
                        mirrored: false
                        x: Math.max(4, root.cardRadius * 0.35)
                        y: 2 * root.christmasU
                    }

                    FestiveHolly {
                        u: Math.max(0.5, root.christmasU * 0.7)
                        leafColor: Festive.green
                        berryColor: Festive.red
                        mirrored: true
                        x: parent.width - width - Math.max(4, root.cardRadius * 0.35)
                        y: 2 * root.christmasU
                    }
                }
            }
        }
    }
}
