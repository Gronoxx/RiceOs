// Workspaces do Hyprland.
//
// O workspace focado nao muda de cor: ele MUDA DE FORMA, esticando numa
// pilula. Forma le mais rapido que cor na visao periferica — voce sabe onde
// esta sem precisar olhar direto para a barra.

import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    spacing: 5

    Repeater {
        model: Hyprland.workspaces

        delegate: Rectangle {
            id: ws
            required property var modelData

            readonly property bool isFocused: modelData.focused
            readonly property bool isActive: modelData.active
            readonly property bool isUrgent: modelData.urgent

            implicitWidth: isFocused ? 26 : 10
            implicitHeight: 10
            radius: height / 2

            color: {
                if (isUrgent) return Theme.error;
                if (isFocused) return Theme.accent;
                if (isActive) return Theme.alpha(Theme.accent, 0.45);
                return Theme.alpha(Theme.fgFaint, 0.35);
            }

            Behavior on implicitWidth {
                NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            }
            Behavior on color {
                ColorAnimation { duration: 200 }
            }

            // Pulso continuo enquanto o workspace pede atencao.
            SequentialAnimation on opacity {
                running: ws.isUrgent
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 500; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 1.00; duration: 500; easing.type: Easing.InOutQuad }
                onRunningChanged: if (!running) ws.opacity = 1
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -5   // alvo de clique maior que o desenho
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: ws.modelData.activate()
                onEntered: if (!ws.isFocused) ws.scale = 1.35
                onExited: ws.scale = 1.0
            }

            Behavior on scale {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
        }
    }
}
