// Botão de aplicativos, no canto esquerdo da barra.
//
// Existe porque um ambiente onde tudo depende de atalho exclui quem ainda não
// os decorou. Um alvo visível e clicável é o mínimo para o sistema ser
// navegável sem manual.

import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root

    implicitWidth: 30
    implicitHeight: Theme.barHeight - 10

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.accent, 0.20) : "transparent"
        Behavior on color { ColorAnimation { duration: 140 } }

        scale: mouse.pressed ? 0.9 : 1.0
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

        // Três traços que viram grade no hover: sugere "lista de coisas"
        // sem usar um logo de distribuição.
        Column {
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: 3
                delegate: Rectangle {
                    required property int index
                    width: mouse.containsMouse ? 13 : 14
                    height: 2
                    radius: 1
                    color: mouse.containsMouse ? Theme.accent : Theme.fgDim
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    Process { id: appsProc;  command: ["qs", "ipc", "call", "apps", "toggle"] }
    Process { id: powerProc; command: ["qs", "ipc", "call", "power", "toggle"] }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.RightButton) powerProc.running = true;
            else appsProc.running = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: "aplicativos  ·  botão direito: energia"
    }
}
