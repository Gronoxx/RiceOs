// Lista de janelas abertas.
//
// Num ambiente de tiling isso seria redundante — você vê tudo na tela. Com
// janelas flutuantes, não: uma janela pode estar atrás de outra, e sem esta
// lista não há como saber o que está aberto nem trazer de volta pelo mouse.

import Quickshell
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    spacing: 5

    readonly property var windows: {
        const out = [];
        if (!Hyprland.toplevels) return out;
        const ws = Hyprland.focusedWorkspace;
        for (const w of Hyprland.toplevels.values) {
            if (!w.title || w.title.length === 0) continue;
            // só as desta área de trabalho: a barra mostra o contexto atual,
            // não tudo que existe na sessão
            if (ws && w.workspace && w.workspace.id !== ws.id) continue;
            out.push(w);
        }
        return out;
    }

    Repeater {
        model: root.windows

        delegate: Rectangle {
            id: task
            required property var modelData

            readonly property bool isActive:
                Hyprland.activeToplevel && Hyprland.activeToplevel.address === modelData.address

            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.min(146, label.implicitWidth + 22)
            implicitHeight: Theme.barHeight - 14
            radius: Theme.radiusSm - 2

            color: task.isActive ? Theme.alpha(Theme.accent, 0.20)
                 : (taskMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.55) : "transparent")
            Behavior on color { ColorAnimation { duration: 140 } }

            // Fio de acento embaixo da janela em foco: marca sem gritar.
            Rectangle {
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                width: task.isActive ? parent.width * 0.55 : 0
                height: 2
                radius: 1
                color: Theme.accent
                Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            }

            Text {
                id: label
                anchors.centerIn: parent
                width: parent.width - 16
                text: task.modelData.title
                color: task.isActive ? Theme.fg : Theme.fgDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 3
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            MouseArea {
                id: taskMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton

                onClicked: mouseEvent => {
                    if (mouseEvent.button === Qt.MiddleButton) {
                        Hyprland.dispatch("closewindow address:" + task.modelData.address);
                    } else {
                        Hyprland.dispatch("focuswindow address:" + task.modelData.address);
                    }
                }
            }

            ToolTipBubble {
                visible: taskMouse.containsMouse
                text: task.modelData.title + "  ·  meio fecha"
            }
        }
    }
}
