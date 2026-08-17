// Linha de volume com barra arrastavel. Usada pelas abas Saida e Entrada.

import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property string label: ""
    property var node: null

    readonly property var nodeAudio: node ? node.audio : null

    spacing: 6

    PwObjectTracker { objects: root.node ? [root.node] : [] }

    RowLayout {
        Layout.fillWidth: true

        Text {
            text: root.label
            color: Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }

        Item { Layout.fillWidth: true }

        Text {
            text: root.nodeAudio ? (root.nodeAudio.muted ? "mudo" : Math.round(root.nodeAudio.volume * 100) + "%") : "--"
            color: root.nodeAudio && root.nodeAudio.muted ? Theme.error : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            font.weight: Font.DemiBold
            Behavior on color { ColorAnimation { duration: 180 } }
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
