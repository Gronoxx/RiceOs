// Lista de dispositivos de audio. Clicar escolhe o padrao.
//
// E' o que permite alternar entre o fone no cabo, o transmissor USB e a saida
// HDMI sem sair do teclado nem abrir as configuracoes do sistema.

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property bool sinks: true

    readonly property var devices: {
        const out = [];
        for (const node of Pipewire.nodes.values) {
            if (!node.isSink === root.sinks) continue;
            if (node.isStream) continue;          // fluxos de app, nao dispositivos
            if (!node.audio) continue;
            out.push(node);
        }
        return out;
    }

    readonly property var currentDefault: root.sinks
        ? Pipewire.defaultAudioSink
        : Pipewire.defaultAudioSource

    spacing: 3

    Repeater {
        model: root.devices

        delegate: Rectangle {
            id: entry
            required property var modelData

            readonly property bool isCurrent: root.currentDefault === modelData

            Layout.fillWidth: true
            implicitHeight: 30
            radius: Theme.radiusSm
            color: entry.isCurrent
                   ? Theme.alpha(Theme.accent, 0.16)
                   : (entryMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.45) : "transparent")

            Behavior on color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 8

                // Ponto de "ativo": some quando nao e' o padrao, mas o espaco
                // fica reservado, entao a lista nao pula ao trocar.
                Rectangle {
                    implicitWidth: 6
                    implicitHeight: 6
                    radius: 3
                    color: Theme.accent
                    opacity: entry.isCurrent ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                Text {
                    Layout.fillWidth: true
                    text: modelData.description || modelData.nickname || modelData.name
                    color: entry.isCurrent ? Theme.fg : Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    font.weight: entry.isCurrent ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
            }

            MouseArea {
                id: entryMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.sinks) Pipewire.preferredDefaultAudioSink = entry.modelData;
                    else Pipewire.preferredDefaultAudioSource = entry.modelData;
                }
            }
        }
    }

    Text {
        visible: root.devices.length === 0
        Layout.fillWidth: true
        text: "nenhum dispositivo"
        color: Theme.fgFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
    }
}
