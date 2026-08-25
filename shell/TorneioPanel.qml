// Painel do torneio de IAs.
//
// Duas telas, e qual delas aparece não é escolha sua — é o estado do sistema:
//
//   ESCOLHA    nenhum torneio em andamento: qual decisão, quais jurados
//   CONDUÇÃO   torneio rodando: o que colar, em qual aba, o que já chegou
//
// O painel não fala com serviço nenhum. Ele põe texto no seu clipboard, foca
// uma janela do seu compositor e lê arquivos seus. Quem envia é você.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    property Item anchorItem: null
    property bool open: false

    function toggle() { root.open = !root.open; }
    function close()   { root.open = false; }

    // Escolha em curso, viva só enquanto o painel está montando um torneio.
    property string decisaoAlvo: ""
    property var    selecionados: ["claude"]
    property int    rodadas: 1
    property string filtro: ""

    readonly property bool montando: !Torneio.ativo || Torneio.estado.concluido === true

    onOpenChanged: if (root.open) Torneio.atualizar()

    Connections {
        target: Torneio
        function onPedirAbertura() { root.open = true; }
    }

    function alternarJurado(nome) {
        const i = root.selecionados.indexOf(nome);
        const copia = root.selecionados.slice();
        if (i >= 0) copia.splice(i, 1); else copia.push(nome);
        root.selecionados = copia;
    }

    PopupWindow {
        id: popup
        visible: root.open

        anchor {
            item: root.anchorItem
            rect.x: root.anchorItem ? root.anchorItem.width / 2 - popup.implicitWidth / 2 : 0
            rect.y: root.anchorItem ? root.anchorItem.height + 12 : 0
        }

        implicitWidth: 430
        implicitHeight: Math.min(660, conteudo.implicitHeight + 36)
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radius
            color: Theme.glass(Theme.surface, 1.55)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.8)

            transform: Translate { y: root.open ? 0 : -10 }
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: conteudo
                // Ancorado nas laterais e no topo, NÃO com `anchors.fill`: com
                // `fill` a altura passa a ser ditada pelo pai e o
                // `implicitHeight` deixa de refletir o conteúdo, então o popup
                // nasce curto e corta a metade de baixo. Mesma armadilha que o
                // painel de áudio documentou.
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 11

                // ── cabeçalho ───────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "TORNEIO"
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                        font.letterSpacing: 1.2
                    }

                    Item { Layout.fillWidth: true }

                    // Selo de nível. Só aparece quando há nível a mostrar, e é
                    // a única coisa do painel que pode ser vermelha — porque é
                    // a única que impede alguma coisa.
                    Rectangle {
                        visible: Torneio.nivel.length > 0
                        implicitWidth: selo.implicitWidth + 16
                        implicitHeight: 20
                        radius: 10
                        readonly property color cor: Torneio.nivel === "VERMELHO" ? Theme.error
                                                   : Torneio.nivel === "AMARELO"  ? Theme.warning
                                                                                  : Theme.success
                        color: Theme.alpha(cor, 0.18)
                        border.width: 1
                        border.color: Theme.alpha(cor, 0.5)
                        Text {
                            id: selo
                            anchors.centerIn: parent
                            text: Torneio.nivel
                            color: parent.cor
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 4
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        // Só na condução. Na tela de escolha, o identificador do
                        // torneio ANTERIOR no cabeçalho lia como se ele fosse o
                        // atual — e o painel inteiro embaixo dizia o contrário.
                        visible: Torneio.ativo && !root.montando
                        text: Torneio.ident + " · " + Torneio.fase.toLowerCase().replace(/_/g, " ")
                        color: Theme.fgDim
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                        elide: Text.ElideLeft
                        Layout.maximumWidth: 190
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1
                            color: Theme.alpha(Theme.border, 0.5) }

                // ══ CONDUÇÃO ═══════════════════════════════════════════════
                ColumnLayout {
                    visible: !root.montando
                    Layout.fillWidth: true
                    spacing: 9

                    Text {
                        visible: Torneio.vermelho
                        Layout.fillWidth: true
                        text: "Decisão vermelha: o briefing não sai desta máquina. "
                            + "Delibera só o jurado que lê o repositório."
                        color: Theme.error
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        visible: !Torneio.esperando && !Torneio.vermelho
                        Layout.fillWidth: true
                        text: "Nada esperando por você agora."
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 2
                    }

                    // Um cartão por jurado que está esperando você colar.
                    Repeater {
                        model: Torneio.aguardando

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: linha.implicitHeight + 16
                            radius: Theme.radiusSm
                            color: Theme.alpha(Theme.overlay, 0.28)
                            border.width: 1
                            border.color: Theme.alpha(Theme.border, 0.45)

                            RowLayout {
                                id: linha
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 9

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: modelData.jurado
                                        color: Theme.fg
                                        font.family: Theme.fontUI
                                        font.pixelSize: Theme.fontSize - 1
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        // O aviso da aba nova não é decoração:
                                        // na primeira rodada cola-se o briefing
                                        // inteiro, e da segunda em diante só a
                                        // mensagem nova, porque o resto já está
                                        // no histórico daquela conversa.
                                        text: (modelData.aba_aberta
                                               ? "só a mensagem nova · "
                                               : "briefing inteiro · ")
                                            + modelData.caracteres + " car. · "
                                            + Math.floor(modelData.esperando_ha / 60) + " min"
                                        color: Theme.fgFaint
                                        font.family: Theme.fontUI
                                        font.pixelSize: Theme.fontSize - 4
                                    }
                                }

                                Rectangle {
                                    implicitWidth: rot.implicitWidth + 22
                                    implicitHeight: 28
                                    radius: 14
                                    color: btMouse.containsMouse
                                           ? Theme.alpha(Theme.accent, 0.28)
                                           : Theme.alpha(Theme.accent, 0.16)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.accent, 0.5)
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        id: rot
                                        anchors.centerIn: parent
                                        text: "󰆏  copiar"
                                        color: Theme.accent
                                        font.family: Theme.fontUI
                                        font.pixelSize: Theme.fontSize - 2
                                        font.weight: Font.DemiBold
                                    }
                                    MouseArea {
                                        id: btMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Torneio.copiar(modelData.jurado)
                                    }
                                }
                            }
                        }
                    }

                    PanelButton {
                        Layout.fillWidth: true
                        visible: !Torneio.vermelho
                        text: Torneio.temAbas ? "Fechar as abas" : "Abrir as abas no workspace"
                        icon: Torneio.temAbas ? "󰅖" : "󰖟"
                        onActivated: Torneio.temAbas ? Torneio.fecharAbas() : Torneio.abrirAbas()
                    }

                    PanelButton {
                        Layout.fillWidth: true
                        visible: Torneio.esperando
                        text: "Cancelar (guarda o que já respondeu)"
                        icon: "󰜺"
                        onActivated: { Torneio.cancelar(); root.close(); }
                    }
                }

                // ══ ESCOLHA ════════════════════════════════════════════════
                ColumnLayout {
                    visible: root.montando
                    Layout.fillWidth: true
                    spacing: 9

                    // O torneio anterior terminou e parou: nada entra no
                    // registro de decisões sem ato seu. Se ninguém disser isso
                    // aqui, o FINAL.md fica esperando numa pasta que você não
                    // tem motivo para abrir.
                    Rectangle {
                        visible: Torneio.ativo && Torneio.fase === "AGUARDANDO_APROVACAO"
                        Layout.fillWidth: true
                        implicitHeight: pend.implicitHeight + 14
                        radius: Theme.radiusSm
                        color: Theme.alpha(Theme.success, 0.12)
                        border.width: 1
                        border.color: Theme.alpha(Theme.success, 0.35)

                        Text {
                            id: pend
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            text: "󰄲  " + Torneio.ident + " terminou · FINAL.md espera sua aprovação"
                            color: Theme.success
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            wrapMode: Text.WordWrap
                        }
                    }

                    Text {
                        text: "DECISÃO"
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                        font.letterSpacing: 1.2
                    }

                    // Filtro antes da lista: são 117 decisões abertas, e rolar
                    // até achar uma é o tipo de atrito que faz a ferramenta não
                    // ser usada.
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: Theme.radiusSm
                        color: Theme.alpha(Theme.overlay, 0.35)
                        border.width: 1
                        border.color: campo.activeFocus ? Theme.alpha(Theme.accent, 0.5)
                                                        : Theme.alpha(Theme.border, 0.45)

                        TextInput {
                            id: campo
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 2
                            clip: true
                            onTextChanged: root.filtro = text.toLowerCase()

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: campo.text.length === 0
                                text: "filtrar por id, texto ou prioridade"
                                color: Theme.fgFaint
                                font: campo.font
                            }
                        }
                    }

                    // ListView aqui é o certo, ao contrário do mixer de áudio:
                    // ali eu queria altura pelo conteúdo e ele não entrega; aqui
                    // quero altura FIXA com rolagem, que é o que ele faz bem.
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 168
                        radius: Theme.radiusSm
                        color: Theme.alpha(Theme.overlay, 0.18)
                        clip: true

                        ListView {
                            id: lista
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 2
                            model: Torneio.decisoes.filter(d => {
                                if (!root.filtro) return true;
                                return (d.id + " " + d.texto + " " + d.prioridade)
                                       .toLowerCase().indexOf(root.filtro) >= 0;
                            })

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool escolhida: root.decisaoAlvo === modelData.id

                                width: lista.width
                                implicitHeight: 34
                                radius: Theme.radiusSm
                                color: escolhida ? Theme.alpha(Theme.accent, 0.18)
                                     : (dMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.45)
                                                             : "transparent")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 7

                                    Rectangle {
                                        implicitWidth: 4
                                        implicitHeight: 18
                                        radius: 2
                                        color: modelData.prioridade === "CRITICAL" ? Theme.error
                                             : modelData.prioridade === "HIGH"     ? Theme.warning
                                             : Theme.alpha(Theme.fgFaint, 0.5)
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.texto
                                            color: escolhida ? Theme.fg : Theme.fgDim
                                            font.family: Theme.fontUI
                                            font.pixelSize: Theme.fontSize - 3
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: modelData.id + " · " + modelData.dias + "d parada"
                                            color: Theme.fgFaint
                                            font.family: Theme.fontUI
                                            font.pixelSize: Theme.fontSize - 5
                                        }
                                    }
                                }

                                MouseArea {
                                    id: dMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.decisaoAlvo = modelData.id
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: lista.count === 0
                            text: Torneio.decisoes.length === 0
                                  ? "thesis.json não carregou" : "nada com esse filtro"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                        }
                    }

                    // ── júri ────────────────────────────────────────────────
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "JÚRI"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            // Número par empata na votação. O aviso é aqui, e
                            // não depois de aberto, porque aqui ainda dá para
                            // consertar com um clique.
                            text: root.selecionados.length + (root.selecionados.length % 2 === 0
                                                              ? " — par, pode empatar" : " jurados")
                            color: root.selecionados.length % 2 === 0 ? Theme.warning : Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 4
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 5

                        Repeater {
                            model: Torneio.estado
                                   ? (Torneio.estado.catalogo || []).filter(j => j.local || j.navegador)
                                   : []

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool ligado: root.selecionados.indexOf(modelData.nome) >= 0
                                readonly property bool usavel: modelData.pronto

                                implicitWidth: chip.implicitWidth + 20
                                implicitHeight: 26
                                radius: 13
                                opacity: usavel ? 1 : 0.4
                                color: ligado ? Theme.alpha(Theme.accent, 0.20)
                                     : (cMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.45)
                                                             : Theme.alpha(Theme.overlay, 0.22))
                                border.width: 1
                                border.color: ligado ? Theme.alpha(Theme.accent, 0.55)
                                                     : Theme.alpha(Theme.border, 0.5)
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Text {
                                    id: chip
                                    anchors.centerIn: parent
                                    // O glifo separa quem lê o repositório aqui
                                    // dentro de quem exige você colar numa aba.
                                    text: (modelData.local ? "󰆍  " : "󰖟  ") + modelData.nome
                                    color: ligado ? Theme.accent : Theme.fgDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: Theme.fontSize - 3
                                    font.weight: ligado ? Font.DemiBold : Font.Normal
                                }

                                MouseArea {
                                    id: cMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: usavel ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                    onClicked: if (usavel) root.alternarJurado(modelData.nome)
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "rodadas de síntese"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                        }
                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: [1, 2]
                            delegate: Rectangle {
                                required property int modelData
                                readonly property bool ligado: root.rodadas === modelData
                                implicitWidth: 26; implicitHeight: 22; radius: 11
                                color: ligado ? Theme.alpha(Theme.accent, 0.20)
                                              : Theme.alpha(Theme.overlay, 0.22)
                                border.width: 1
                                border.color: ligado ? Theme.alpha(Theme.accent, 0.55)
                                                     : Theme.alpha(Theme.border, 0.5)
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: ligado ? Theme.accent : Theme.fgDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: Theme.fontSize - 3
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.rodadas = modelData
                                }
                            }
                        }
                    }

                    PanelButton {
                        Layout.fillWidth: true
                        enabled: root.decisaoAlvo.length > 0 && root.selecionados.length > 0
                        opacity: enabled ? 1 : 0.45
                        text: root.decisaoAlvo.length > 0
                              ? ("Abrir torneio de " + root.decisaoAlvo)
                              : "Escolha uma decisão"
                        icon: "󰭻"
                        onActivated: {
                            if (!enabled) return;
                            Torneio.abrir(root.decisaoAlvo, root.selecionados, root.rodadas);
                            root.close();
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "O briefing é gerado e classificado antes de qualquer envio. "
                            + "Em vermelho, o júri de navegador não entra."
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 4
                        wrapMode: Text.WordWrap
                    }
                }

                Text {
                    visible: Torneio.ultimoErro.length > 0
                    Layout.fillWidth: true
                    text: Torneio.ultimoErro
                    color: Theme.error
                    font.family: Theme.fontUI
                    font.pixelSize: Theme.fontSize - 4
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }
    }
}
