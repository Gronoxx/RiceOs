// Torneio de IAs, na barra.
//
// Ele fica sempre na barra, e isso foi uma correção: a primeira versão sumia
// em repouso, o que era elegante e errado — o painel só abre por este módulo,
// então esconder o módulo escondia junto a única porta de entrada para abrir um
// torneio. Em repouso ele é só o glifo apagado, sem texto; o silêncio vem de
// não dizer nada, não de não estar lá.
//
// Em atividade, o que precisa comunicar de longe é uma coisa só: **você está
// segurando a fila?** Enquanto o Claude pensa, nada a fazer; quando um jurado
// de navegador entra em espera, quem precisa agir é você, e o glifo pulsa até
// que aja.

import Quickshell
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    readonly property int esperando: Torneio.aguardando.length
    readonly property bool minhaVez: root.esperando > 0

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Text {
            id: glifo
            // `󰭻` é balão de conversa múltiplo — deliberação entre vários. O
            // primeiro glifo que escolhi (`󰡵`) existia na fonte, mas renderizava
            // um velocímetro: no Nerd Font o nome do ponto de código e o desenho
            // nem sempre andam juntos, e isso só aparece olhando.
            text: Torneio.vermelho ? "󰦝" : "󰭻"
            color: Torneio.vermelho ? Theme.error
                 : root.minhaVez ? Theme.accent
                 : Torneio.ativo ? Theme.fgDim
                                 : Theme.fgFaint
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize + 1
            Behavior on color { ColorAnimation { duration: 200 } }

            // Pulso lento, e só quando a bola está com você. Animação que roda
            // o tempo todo vira ruído de fundo e deixa de significar nada — é a
            // mesma razão pela qual o módulo da tese só pulsa em prazo vencido.
            // `onStopped` no próprio animador, e não um `onRunningChanged` no
            // Text: `running` é propriedade da animação, não do Text — e uma
            // animação em `on opacity` toma conta da propriedade, então ao
            // parar ela deixaria o glifo congelado em meio-fade sem isto.
            SequentialAnimation on opacity {
                running: root.minhaVez
                loops: Animation.Infinite
                onStopped: glifo.opacity = 1
                NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0;  duration: 1100; easing.type: Easing.InOutSine }
            }
        }

        Text {
            // Em repouso não há texto: um rótulo permanente dizendo "torneio"
            // ocuparia a barra para não informar nada.
            visible: text.length > 0
            text: !Torneio.ativo || Torneio.estado.concluido === true ? ""
                  : root.minhaVez
                  ? (root.esperando === 1
                     ? Torneio.aguardando[0].jurado
                     : root.esperando + " esperando você")
                  : Torneio.fase.toLowerCase().replace(/_/g, " ")
            color: root.minhaVez ? Theme.fg : Theme.fgDim
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize - 2
            font.weight: root.minhaVez ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            Layout.maximumWidth: 170
            Behavior on color { ColorAnimation { duration: 200 } }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: mouse => {
            // Botão do meio no módulo copia o prompt do único jurado pendente:
            // no caso mais comum — um esperando — abrir o painel para clicar em
            // "copiar" é um passo a mais sem nenhuma decisão dentro dele.
            if (mouse.button === Qt.MiddleButton && root.esperando === 1)
                Torneio.copiar(Torneio.aguardando[0].jurado);
            else
                painel.toggle();
        }
    }

    TorneioPanel {
        id: painel
        anchorItem: root
    }
}
