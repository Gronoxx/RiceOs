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
                font.family: Theme.fontUI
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

                // SINTAXE LUA, nao a classica.
                //
                // Ate' 23/08/2026 isto era `dispatch("focuswindow address:...")`,
                // a forma de sempre. Com a config em Lua ela NAO funciona: o
                // compositor devolve "')' expected near 'address'" e nada
                // acontece — em silencio, porque o erro volta para quem chamou e
                // nao vai para o log. Ou seja, clicar aqui nao fazia nada desde
                // a migracao. Conferido a mao.
                onClicked: mouseEvent => {
                    // O 0x TEM de entrar aqui. O Quickshell entrega o
                    // endereco SEM prefixo ("55e82a894030") e o Hyprland so'
                    // casa COM ("0x55e82a894030") — o dispatch e' aceito, nao
                    // acha janela nenhuma e nao faz nada, em silencio. E' a
                    // mesma armadilha que ja tinha custado uma sessao no
                    // Minimize.qml; aqui ela deixou os itens da barra de
                    // janelas inertes desde que foram escritos. Medido com
                    // clique injetado em 25/08/2026.
                    const bruto = String(task.modelData.address || "");
                    const end = bruto.indexOf("0x") === 0 ? bruto : "0x" + bruto;
                    const alvo = "[[address:" + end + "]]";
                    if (mouseEvent.button === Qt.MiddleButton) {
                        // `close` ignora o seletor de janela: foca primeiro.
                        Hyprland.dispatch("hl.dsp.focus({ window = " + alvo + " })");
                        Hyprland.dispatch("hl.dsp.window.close()");
                    } else {
                        Hyprland.dispatch("hl.dsp.focus({ window = " + alvo + " })");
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
