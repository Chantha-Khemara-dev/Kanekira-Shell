pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.nexus.common
import qs.modules.launcher.services

PageBase {
    id: root

    title: Tr.tr("Colours")
    isSubPage: true

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        Timer {
            id: reloadTimer

            interval: 250
            onTriggered: Schemes.reload()
        }

        Connections {
            function onSchemeChanged(): void {
                Schemes.reload();
            }
            function onFlavourChanged(): void {
                Schemes.reload();
            }

            target: Colours
        }

        SectionHeader {
            first: true
            text: Tr.tr("Colour schemes")
        }

        Repeater {
            model: Schemes.list

            ConnectedRect {
                id: schemeRow

                required property var modelData
                required property int index

                readonly property bool isCurrent: Schemes.currentScheme === `${modelData.name} ${modelData.flavour}`

                Layout.fillWidth: true
                first: index === 0
                last: index === Schemes.list.length - 1
                implicitHeight: row.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    onClicked: {
                        Quickshell.execDetached(["caelestia", "scheme", "set", "-n", schemeRow.modelData.name, "-f", schemeRow.modelData.flavour]);
                        reloadTimer.restart();
                    }
                }

                RowLayout {
                    id: row

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    Row {
                        spacing: Tokens.spacing.extraSmall / 2

                        Rectangle {
                            width: Tokens.padding.medium * 1.2
                            height: width
                            radius: width / 2
                            color: schemeRow.modelData.colours?.primary ? `#${schemeRow.modelData.colours.primary}` : Colours.palette.m3primary
                        }

                        Rectangle {
                            width: Tokens.padding.medium * 1.2
                            height: width
                            radius: width / 2
                            color: schemeRow.modelData.colours?.secondary ? `#${schemeRow.modelData.colours.secondary}` : Colours.palette.m3secondary
                        }

                        Rectangle {
                            width: Tokens.padding.medium * 1.2
                            height: width
                            radius: width / 2
                            color: schemeRow.modelData.colours?.tertiary ? `#${schemeRow.modelData.colours.tertiary}` : Colours.palette.m3tertiary
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: `${schemeRow.modelData.name} (${schemeRow.modelData.flavour})`
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                    }

                    MaterialIcon {
                        visible: schemeRow.isCurrent
                        text: "check"
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }

        SectionHeader {
            text: Tr.tr("Material 3 variants")
        }

        Repeater {
            model: M3Variants.list

            ConnectedRect {
                id: variantRow

                required property var modelData
                required property int index

                readonly property bool isCurrent: Schemes.currentVariant === modelData.variant

                Layout.fillWidth: true
                first: index === 0
                last: index === M3Variants.list.length - 1
                implicitHeight: vRow.implicitHeight + Tokens.padding.medium * 2

                StateLayer {
                    onClicked: {
                        Quickshell.execDetached(["caelestia", "scheme", "set", "-v", variantRow.modelData.variant]);
                        reloadTimer.restart();
                    }
                }

                RowLayout {
                    id: vRow

                    anchors.fill: parent
                    anchors.margins: Tokens.padding.medium
                    anchors.leftMargin: Tokens.padding.largeIncreased
                    anchors.rightMargin: Tokens.padding.largeIncreased
                    spacing: Tokens.spacing.medium

                    MaterialIcon {
                        text: variantRow.modelData.icon
                        color: Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.medium
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            Layout.fillWidth: true
                            text: variantRow.modelData.name
                            font: Tokens.font.body.small
                            elide: Text.ElideRight
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: variantRow.modelData.description
                            color: Colours.palette.m3outline
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                        }
                    }

                    MaterialIcon {
                        visible: variantRow.isCurrent
                        text: "check"
                        color: Colours.palette.m3primary
                        fontStyle: Tokens.font.icon.medium
                    }
                }
            }
        }
    }
}
