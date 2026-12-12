import QtQuick
import QtQuick.Layouts
import Quickshell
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
    readonly property real widgetCornerRadius: (_wHost && _wHost.widgetCornerRadius !== undefined && _wHost.widgetCornerRadius !== null) ? Number(_wHost.widgetCornerRadius) : -1
    readonly property real hostBlur: (_wHost && _wHost.widgetBlurOverride !== undefined && _wHost.widgetBlurOverride !== null) ? Number(_wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (_wHost && _wHost.widgetGlassOverride !== undefined && _wHost.widgetGlassOverride !== null) ? Number(_wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: root.hostBlur === 0 && root.hostGlass === 0 && root._wHost && root._wHost.liquidOverride === 0
    readonly property color effPlateColor: (root.hostGlass > 0 && !(root.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.surface0
    readonly property real effPlateAlpha: {
        let a = ThemeBackend.elementOpacity * root.surfaceOpacity;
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
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 220
    property real minHeight: 220
    property real maxWidth: 560
    property real maxHeight: 600
    property real minAspect: 0.6
    property real maxAspect: 1.6

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 280, root.height / 300)))
    function u(v) { return v * root.k; }

    readonly property string dateKey: Qt.formatDate(DateTime.now, "yyyy-MM-dd")
    readonly property var today: {
        let p = root.dateKey.split("-");
        return new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2]));
    }
    readonly property var loc: Qt.locale(I18n.qtLocaleName)

    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible
    readonly property color accent: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve

    readonly property real chipRadius: Math.min(root.u(12), Math.max(root.u(5), ThemeBackend.borderRadius))
    readonly property string weekday: root.loc.standaloneDayName(root.today.getDay(), Locale.LongFormat).toUpperCase()

    readonly property string monthName: {
        let m = root.loc.standaloneMonthName(root.today.getMonth(), Locale.LongFormat);
        return m.charAt(0).toUpperCase() + m.slice(1);
    }

    readonly property int weekNumber: {
        let d = new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate() + 3 - (root.today.getDay() + 6) % 7);
        let jan4 = new Date(d.getFullYear(), 0, 4);
        return 1 + Math.round(((d - jan4) / 86400000 - 3 + (jan4.getDay() + 6) % 7) / 7);
    }

    readonly property var dayLabels: [I18n.t("calendar.days.mo"), I18n.t("calendar.days.tu"), I18n.t("calendar.days.we"), I18n.t("calendar.days.th"), I18n.t("calendar.days.fr"), I18n.t("calendar.days.sa"), I18n.t("calendar.days.su")]

    readonly property var week: {
        let offset = (root.today.getDay() + 6) % 7;
        let days = [];
        for (let i = 0; i < 7; i++) {
            let d = new Date(root.today.getFullYear(), root.today.getMonth(), root.today.getDate() - offset + i);
            days.push({ day: d.getDate(), label: root.dayLabels[i], isToday: i === offset, isCurrentMonth: d.getMonth() === root.today.getMonth() });
        }
        return days;
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)
        radius: root.widgetCornerRadius >= 0 ? root.widgetCornerRadius : (ThemeBackend.borderRadius)

        WallpaperBlur {
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.onFor("widgets")
            opacity: root.surfaceOpacity
            anchors.fill: parent
            sourceComponent: Rectangle {
                radius: cardBg.radius
                enabled: false
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.07) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.u(16)
        spacing: root.u(12)

        RowLayout {
            id: header
            readonly property real fit: Math.min(1, (root.width - root.u(32)) * 0.42 / root.u(145.6))
            function hu(v) { return root.u(v) * header.fit; }
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Item {
                Layout.fillWidth: true
                Layout.horizontalStretchFactor: 1
            }

            CalendarCookie {
                Layout.preferredWidth: header.hu(145.6)
                Layout.preferredHeight: header.hu(145.6)
                Layout.fillHeight: true
                Layout.leftMargin: header.hu(3.9)
                Layout.alignment: Qt.AlignVCenter
                color: root.accent
                shapeOpacity: 0.18

                Text {
                    anchors.centerIn: parent
                    text: root.today.getDate()
                    color: root.accent
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: header.hu(83.2)
                    font.weight: Font.Black
                }

                Loader {
                    active: Festive.onFor("widgets")
                    anchors.fill: parent
                    sourceComponent: Item {
                        id: hatHost
                        enabled: false
                        readonly property real side: Math.min(width, height)
                        readonly property real shapeX: (width - side) / 2
                        readonly property real shapeY: (height - side) / 2

                        SantaHat {
                            u: Math.max(0.5, hatHost.side / 62)
                            swaying: root.christmasRunning
                            baseRotation: I18n.rtl ? 16 : -16
                            felt: Festive.red
                            x: I18n.rtl ? hatHost.shapeX + hatHost.side - width * 0.82 - hatHost.side * 0.04 : hatHost.shapeX - width * 0.18 + hatHost.side * 0.04
                            y: hatHost.shapeY - height * 0.4
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.horizontalStretchFactor: 2
                Layout.leftMargin: header.hu(20.8)
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root.weekday
                    elide: Text.ElideRight
                    color: Festive.onFor("widgets") ? Festive.green : ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(8, header.hu(14.3))
                    font.weight: Font.Bold
                    font.letterSpacing: header.hu(2)
                }

                Text {
                    Layout.fillWidth: true
                    text: root.monthName
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: header.hu(33.8)
                    font.weight: Font.Black
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: Math.max(8, header.hu(18.2))
                }

                Row {
                    Layout.topMargin: header.hu(7.8)
                    Layout.leftMargin: -header.hu(5.2)
                    spacing: header.hu(5.2)

                    Rectangle {
                        implicitWidth: yearText.implicitWidth + header.hu(20.8)
                        implicitHeight: yearText.implicitHeight + header.hu(10.4)
                        radius: Math.min(height / 2, root.chipRadius)
                        color: Qt.alpha(Festive.onFor("widgets") ? Festive.gold : ThemeBackend.mauve, 0.18)

                        Text {
                            id: yearText
                            anchors.centerIn: parent
                            text: root.today.getFullYear()
                            color: Festive.onFor("widgets") ? Festive.gold : ThemeBackend.mauve
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, header.hu(15.6))
                            font.weight: Font.Bold
                        }
                    }

                    Rectangle {
                        implicitWidth: weekText.implicitWidth + header.hu(20.8)
                        implicitHeight: weekText.implicitHeight + header.hu(10.4)
                        radius: Math.min(height / 2, root.chipRadius)
                        color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)

                        Text {
                            id: weekText
                            anchors.centerIn: parent
                            text: I18n.t("widgets.calendarFace.week", { week: root.weekNumber })
                            color: ThemeBackend.subtext1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, header.hu(15.6))
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: root.u(3)

            Repeater {
                model: root.week

                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: root.u(50)
                    radius: root.chipRadius
                    color: modelData.isToday ? root.accent : Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity * 0.45)

                    Column {
                        anchors.centerIn: parent
                        spacing: root.u(3)

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.label
                            color: modelData.isToday ? Qt.alpha(ThemeBackend.base, 0.7) : ThemeBackend.overlay1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(10))
                            font.weight: Font.Black
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.day
                            color: modelData.isToday ? ThemeBackend.base : (modelData.isCurrentMonth ? ThemeBackend.text : ThemeBackend.subtext0)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Math.max(8, root.u(15))
                            font.weight: Font.Bold
                        }
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: cardBg.radius
            seed: 809
        }
    }
}
