import QtQuick
import Caelestia.Config
import qs.components
import qs.services

Item {
    id: root

    property real from: 0
    property real to: 99
    property real stepSize: 1
    property real value: 0
    property bool editable: true
    property int repeatRate: 350
    property int repeatDecay: 50
    property int cLayer: 1

    readonly property int decimals: stepSize < 1 ? Math.max(1, Math.ceil(-Math.log10(stepSize))) : 0

    signal valueModified()

    function stepBy(delta: real): void {
        let next = Math.max(root.from, Math.min(root.to, root.value + delta));
        if (root.decimals > 0) {
            const factor = Math.pow(10, root.decimals);
            next = Math.round(next * factor) / factor;
        } else {
            next = Math.round(next);
        }
        if (next !== root.value) {
            root.value = next;
            root.valueModified();
        }
    }

    function increase(): void {
        stepBy(root.stepSize);
    }

    function decrease(): void {
        stepBy(-root.stepSize);
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    Row {
        id: row

        spacing: Tokens.spacing.extraSmall / 2

        IconButton {
            id: downButton

            topRightRadius: pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
            bottomRightRadius: pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall

            icon: "remove"
            disabledColour: Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.4)
            color: disabled ? disabledColour : Colours.layer(Colours.palette.m3surfaceContainerHighest, root.cLayer)
            type: IconButton.Text
            padding: Tokens.padding.small
            isRound: true
            label.anchors.horizontalCenterOffset: pressed ? 0 : 2
            disabled: !root.enabled || root.value <= root.from
            stateLayer.preventStealing: true

            onClicked: {
                if (!repeatTimer.didRepeat)
                    root.decrease();
            }

            Behavior on topRightRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on bottomRightRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on label.anchors.horizontalCenterOffset {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        TextFieldBase {
            id: valueField

            function commitText(): void {
                const parsed = Number(text.trim());
                if (!Number.isFinite(parsed)) {
                    text = root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value));
                    return;
                }
                let next = Math.max(root.from, Math.min(root.to, parsed));
                if (root.decimals > 0) {
                    const factor = Math.pow(10, root.decimals);
                    next = Math.round(next * factor) / factor;
                } else {
                    next = Math.round(next);
                }
                if (next !== root.value) {
                    root.value = next;
                    root.valueModified();
                }
                text = root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value));
            }

            text: root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value))
            readOnly: !root.editable || !root.enabled
            inputMethodHints: Qt.ImhFormattedNumbersOnly

            leftPadding: Tokens.padding.medium
            rightPadding: Tokens.padding.medium

            implicitWidth: 65
            implicitHeight: downButton.implicitHeight
            horizontalAlignment: Qt.AlignHCenter

            Connections {
                function onValueChanged(): void {
                    if (!valueField.activeFocus)
                        valueField.text = root.decimals > 0 ? root.value.toFixed(root.decimals) : String(Math.round(root.value));
                }

                target: root
            }

            onEditingFinished: commitText()
            Keys.onReturnPressed: {
                commitText();
                focus = false;
            }
            Keys.onEnterPressed: {
                commitText();
                focus = false;
            }

            background: StyledRect {
                radius: Tokens.rounding.extraSmall
                color: Colours.layer(Colours.palette.m3surfaceContainerHighest, root.cLayer)
            }
        }

        IconButton {
            id: upButton

            topLeftRadius: pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall
            bottomLeftRadius: pressed ? Tokens.rounding.small : Tokens.rounding.extraSmall

            icon: "add"
            disabledColour: Qt.alpha(Colours.palette.m3surfaceContainerHighest, 0.4)
            color: disabled ? disabledColour : Colours.layer(Colours.palette.m3surfaceContainerHighest, root.cLayer)
            type: IconButton.Text
            padding: Tokens.padding.small
            isRound: true
            label.anchors.horizontalCenterOffset: pressed ? 0 : -2
            disabled: !root.enabled || root.value >= root.to
            stateLayer.preventStealing: true

            onClicked: {
                if (!repeatTimer.didRepeat)
                    root.increase();
            }

            Behavior on topLeftRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on bottomLeftRadius {
                Anim {
                    type: Anim.DefaultEffects
                }
            }

            Behavior on label.anchors.horizontalCenterOffset {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    Timer {
        id: repeatTimer

        property bool didRepeat: false

        running: upButton.pressed || downButton.pressed
        onRunningChanged: {
            interval = root.repeatRate;
            if (running)
                didRepeat = false;
        }

        interval: root.repeatRate
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            didRepeat = true;
            if (upButton.pressed)
                root.increase();
            else if (downButton.pressed)
                root.decrease();
            interval = Math.max(65, interval - root.repeatDecay);
        }
    }
}
