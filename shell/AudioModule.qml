// Audio.
//
// Barra: icone + volume, com uma faixa de nivel que responde ao PICO REAL do
// som tocando (PwNodePeakMonitor), nao ao volume configurado. Rolar sobre o
// modulo ajusta o volume; clique abre o painel completo.

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sinkAudio: sink ? sink.audio : null
    readonly property real volume: sinkAudio ? sinkAudio.volume : 0
    readonly property bool muted: sinkAudio ? sinkAudio.muted : false

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Theme.barHeight - 12

    // Sem o tracker, o PipeWire nao mantem as propriedades do node vivas.
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    PwNodePeakMonitor {
        id: peakMonitor
        node: Pipewire.defaultAudioSink
        enabled: true
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.5) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Text {
            text: {
                if (root.muted) return "󰝟";
                if (root.volume < 0.01) return "󰕿";
                if (root.volume < 0.5) return "󰖀";
                return "󰕾";
            }
            color: root.muted ? Theme.fgFaint : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize + 2
            Behavior on color { ColorAnimation { duration: 200 } }
        }

        // Faixa de nivel: o pico real do audio, suavizado na descida para nao
        // tremer. Sobe instantaneo, cai devagar — como um VU de verdade.
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 22
            implicitHeight: 3
            radius: 1.5
            color: Theme.alpha(Theme.fgFaint, 0.3)

            Rectangle {
                id: peakBar
                height: parent.height
                radius: parent.radius
                width: parent.width * Math.min(1, peakMonitor.peak * 1.6)
                color: Theme.accent

                Behavior on width {
                    NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                }
                Behavior on color { ColorAnimation { duration: Theme.transition } }
            }
        }

        Text {
            text: root.muted ? "--" : Math.round(root.volume * 100)
            color: Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: 22
            Behavior on color { ColorAnimation { duration: Theme.transition } }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton

        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.MiddleButton) {
                if (root.sinkAudio) root.sinkAudio.muted = !root.sinkAudio.muted;
            } else {
                audioPanel.toggle();
            }
        }

        onWheel: wheelEvent => {
            if (!root.sinkAudio) return;
            const step = wheelEvent.angleDelta.y > 0 ? 0.03 : -0.03;
            root.sinkAudio.volume = Math.max(0, Math.min(1, root.sinkAudio.volume + step));
            wheelEvent.accepted = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse && !audioPanel.open
        text: root.sink ? (root.sink.description || root.sink.name) : "sem saida"
    }

    AudioPanel {
        id: audioPanel
        anchorItem: root
    }
}
