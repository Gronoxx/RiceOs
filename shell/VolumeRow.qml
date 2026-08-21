// Linha de volume com barra arrastavel.
//
// Usada em tres lugares com formas diferentes: as abas Saida e Entrada (com
// rotulo de texto) e o mixer por aplicativo (com icone do app). E' o mesmo
// componente de proposito — o slider, o arrasto, a roda e o clamp ja' estavam
// resolvidos aqui, e duplicar isso num `StreamRow` seria duplicar tambem os
// bugs futuros.

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property string label: ""
    property var node: null
    // Caminho de icone, do jeito que o AppMenu ja' resolve. Vazio mantem o
    // layout identico ao de antes: nenhum espaco reservado.
    property string iconSource: ""

    readonly property var nodeAudio: node ? node.audio : null

    spacing: 6

    PwObjectTracker { objects: root.node ? [root.node] : [] }

    RowLayout {
        Layout.fillWidth: true

        Image {
            visible: root.iconSource !== ""
            source: root.iconSource
            sourceSize.width: 16
            sourceSize.height: 16
            Layout.preferredWidth: visible ? 16 : 0
            Layout.preferredHeight: 16
        }

        Text {
            Layout.fillWidth: root.iconSource !== ""
            text: root.label
            color: Theme.fgDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize - 1
            elide: Text.ElideRight
        }

        Item { Layout.fillWidth: true }

        // O texto que ANUNCIA o mudo e' o mesmo que se clica para desmutar:
        // indicador e afordancia no mesmo lugar, em vez de um botao extra que
        // repetiria a informacao ao lado.
        Text {
            id: leitura
            text: root.nodeAudio ? (root.nodeAudio.muted ? "mudo" : Math.round(root.nodeAudio.volume * 100) + "%") : "--"
            color: root.nodeAudio && root.nodeAudio.muted
                   ? Theme.error
                   : (mudo.containsMouse ? Theme.accent : Theme.fg)
            font.family: Theme.fontMono
            font.pixelSize: Theme.fontSize - 1
            font.weight: Font.DemiBold
            Behavior on color { ColorAnimation { duration: 180 } }

            MouseArea {
                id: mudo
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.nodeAudio) root.nodeAudio.muted = !root.nodeAudio.muted;
                }
            }
        }
    }

    Rectangle {
        id: track
        Layout.fillWidth: true
        implicitHeight: 6
        radius: 3
        color: Theme.alpha(Theme.overlay, 0.55)

        Rectangle {
            id: fill
            height: parent.height
            radius: parent.radius
            width: parent.width * (root.nodeAudio ? root.nodeAudio.volume : 0)
            color: root.nodeAudio && root.nodeAudio.muted ? Theme.fgFaint : Theme.accent

            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on width {
                enabled: !drag.pressed   // sem lag enquanto o dedo esta na barra
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }

        // Marcador de 100%: passar disso amplifica e pode distorcer.
        Rectangle {
            x: parent.width - 1
            width: 1
            height: parent.height
            color: Theme.alpha(Theme.fg, 0.25)
        }

        MouseArea {
            id: drag
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor

            function apply(mx) {
                if (!root.nodeAudio) return;
                root.nodeAudio.volume = Math.max(0, Math.min(1, (mx + 6) / track.width));
            }

            onPressed: mouseEvent => apply(mouseEvent.x)
            onPositionChanged: mouseEvent => { if (pressed) apply(mouseEvent.x); }
            onWheel: wheelEvent => {
                if (!root.nodeAudio) return;
                const step = wheelEvent.angleDelta.y > 0 ? 0.03 : -0.03;
                root.nodeAudio.volume = Math.max(0, Math.min(1, root.nodeAudio.volume + step));
            }
        }
    }
}
