// Botão de energia.
//
// O menu já existia — em `Super+X` e no botão direito do ícone de aplicativos.
// Nenhum dos dois é descobrível: em 26/08/2026 o pedido foi "o OS não tem botão
// de desligar, suspender e reiniciar", sem saber que o menu estava ali desde o
// começo. Recurso que só existe atrás de um gesto que ninguém adivinha não
// existe. É o mesmo raciocínio que o AppsButton.qml já registrava sobre atalhos.
//
// Fica na ponta direita, sozinho na cápsula. Windows, macOS, GNOME e KDE põem o
// controle de sessão no fim da barra, e é para lá que a mão vai procurar. Estar
// separado do relógio também conta: é o único controle destrutivo da barra e não
// deve encostar num clique que troca tema.
//
// Clicar aqui só ABRE o menu. Reiniciar e desligar pedem segunda confirmação lá
// dentro, então não existe gesto único que derrube a máquina.
//
// Suspender pode não aparecer: nesta máquina os alvos de suspensão estão
// mascarados no systemd desde 21/05/2026. O PowerMenu pergunta ao logind em vez
// de esconder por constante, então o botão volta sozinho se isso for revertido.

import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: root

    implicitWidth: 26
    implicitHeight: Theme.barHeight - 12

    // O `PowerMenu {}` do shell.qml não tem id, e id declarado num arquivo não
    // alcança outro. A rota é o IPC que ele mesmo publica (target "power") — a
    // mesma que o AppsButton usa no botão direito.
    Process { id: powerProc; command: ["qs", "ipc", "call", "power", "toggle"] }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.50) : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }

        scale: mouse.pressed ? 0.9 : 1.0
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    }

    // O glifo fica cinza e só vira vermelho no hover. Vermelho fixo na barra
    // leria como alarme permanente; vermelho no hover diz "isto encerra coisas"
    // no instante em que a informação é útil.
    Text {
        anchors.centerIn: parent
        text: "󰐥"
        color: mouse.containsMouse ? Theme.error : Theme.fgDim
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 3
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        // O `running = false` antes NÃO é superstição: pedir `running = true`
        // num Process ainda vivo é no-op SILENCIOSO, e o clique não faz nada.
        // Mesmo erro já documentado no AppsButton.qml.
        onClicked: {
            powerProc.running = false;
            powerProc.running = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: "energia  ·  Super+X"
    }
}
