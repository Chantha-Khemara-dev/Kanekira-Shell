pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.waffle.looks
import qs.modules.waffle.settings

WSettingsPage {
    id: root
    settingsPageIndex: 10
    pageTitle: Translation.tr("About")
    pageIcon: "info"
    pageDescription: Translation.tr("Hyprland Win11 & Serpantinum system information")
    
    // Hero card — project identity
    WSettingsCard {
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            Layout.topMargin: 8
            Layout.bottomMargin: 4
            spacing: 18

            Rectangle {
                Layout.preferredWidth: 72
                Layout.preferredHeight: 72
                Layout.alignment: Qt.AlignVCenter
                radius: Looks.radius.medium
                color: Looks.colors.bg2

                Text {
                    anchors.centerIn: parent
                    text: "󰖳"
                    font.pixelSize: 38
                    color: Looks.colors.accent
                }
            }
            
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                
                WText {
                    text: "Hyprland Win11"
                    font.pixelSize: Looks.font.pixelSize.xlarger * 1.4
                    font.weight: Looks.font.weight.stronger
                }
                
                WText {
                    text: Translation.tr("Windows 11 UI Mode for Hyprland (Paired with Serpantinum)")
                    font.pixelSize: Looks.font.pixelSize.normal
                    color: Looks.colors.subfg
                }
                
                RowLayout {
                    spacing: 8
                    Layout.topMargin: 4
                    
                    // Version badge
                    Rectangle {
                        implicitWidth: versionLabel.implicitWidth + 16
                        implicitHeight: 24
                        radius: Looks.radius.small
                        color: Looks.colors.accent
                        
                        WText {
                            id: versionLabel
                            anchors.centerIn: parent
                            text: "Mode 2 • Win11"
                            font.pixelSize: Looks.font.pixelSize.small
                            font.weight: Looks.font.weight.strong
                            color: Looks.colors.accentFg
                        }
                    }
                    
                    // Compositor badge
                    Rectangle {
                        implicitWidth: compLabel.implicitWidth + 16
                        implicitHeight: 24
                        radius: Looks.radius.small
                        color: Looks.colors.bg2
                        
                        WText {
                            id: compLabel
                            anchors.centerIn: parent
                            text: "Hyprland"
                            font.pixelSize: Looks.font.pixelSize.small
                            color: Looks.colors.subfg
                        }
                    }
                    
                    // Framework badge
                    Rectangle {
                        implicitWidth: fwLabel.implicitWidth + 16
                        implicitHeight: 24
                        radius: Looks.radius.small
                        color: Looks.colors.bg2
                        
                        WText {
                            id: fwLabel
                            anchors.centerIn: parent
                            text: "CachyOS • Qt 6"
                            font.pixelSize: Looks.font.pixelSize.small
                            color: Looks.colors.subfg
                        }
                    }
                }
            }
        }
    }

    // 3-Mode UI Switcher
    WSettingsCard {
        title: Translation.tr("UI Mode")
        icon: "desktop"

        WSettingsButton {
            label: Translation.tr("Switch to Serpantinum UI (Mode 1)")
            description: Translation.tr("Shortcut: Win + Shift + W — Cycle between Serpantinum, Windows 11 UI and Caelestia")
            icon: "arrow-sync"
            buttonText: Translation.tr("Switch")
            onButtonClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "serpantinum"])
        }

        WSettingsButton {
            label: Translation.tr("Switch to Caelestia Shell (Mode 3)")
            description: Translation.tr("Switch directly to the full Caelestia Shell")
            icon: "arrow-sync"
            buttonText: Translation.tr("Switch")
            onButtonClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "caelestia"])
        }
    }

    // Links
    WSettingsCard {
        title: Translation.tr("Links")
        icon: "open"
        
        WSettingsButton {
            label: Translation.tr("Serpantinum (Kanekira-Shell)")
            description: "github.com/Chantha-Khemara-dev/Kanekira-Shell"
            icon: "globe-search"
            buttonText: Translation.tr("Open")
            onButtonClicked: Qt.openUrlExternally("https://github.com/Chantha-Khemara-dev/Kanekira-Shell")
        }

        WSettingsButton {
            label: Translation.tr("Hyprland Wiki")
            description: "wiki.hypr.land"
            icon: "library"
            buttonText: Translation.tr("Open")
            onButtonClicked: Qt.openUrlExternally("https://wiki.hypr.land/")
        }
        
        WSettingsButton {
            label: Translation.tr("Quickshell Documentation")
            description: "quickshell.outfoxxed.me"
            icon: "globe-search"
            buttonText: Translation.tr("Open")
            onButtonClicked: Qt.openUrlExternally("https://quickshell.outfoxxed.me")
        }
    }
    
    // Credits
    WSettingsCard {
        title: Translation.tr("Credits")
        icon: "people"
        
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 0
            Layout.rightMargin: 0
            Layout.bottomMargin: 6
            spacing: 12
            
            WText {
                Layout.fillWidth: true
                text: Translation.tr("Hyprland Dual-Mode Desktop Shell: Serpantinum (Mode 1) & Windows 11 UI (Mode 2) on CachyOS.")
                wrapMode: Text.WordWrap
                font.pixelSize: Looks.font.pixelSize.normal
                color: Looks.colors.subfg
                lineHeight: 1.3
            }
            
            WText {
                Layout.fillWidth: true
                text: Translation.tr("Powered by Hyprland and Quickshell.")
                wrapMode: Text.WordWrap
                font.pixelSize: Looks.font.pixelSize.normal
                color: Looks.colors.subfg
                lineHeight: 1.3
            }
        }
    }
    
    // System Info
    WSettingsCard {
        title: Translation.tr("System Info")
        icon: "info"
        
        WSettingsRow {
            label: Translation.tr("Config path")
            description: (Quickshell.env("HOME") || "~") + "/.config/serpantinum/"
            icon: "settings"
        }
        
        WSettingsRow {
            label: Translation.tr("Shell path")
            description: Qt.resolvedUrl("../../../..").toString().replace("file://", "")
            icon: "folder"
        }
        
        WSettingsRow {
            label: Translation.tr("UI Mode")
            description: "Windows 11 UI (Mode 2) ↔ Serpantinum (Mode 1)"
            icon: "app-generic"
        }
    }
}
