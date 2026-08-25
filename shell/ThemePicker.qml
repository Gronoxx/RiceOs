// Seletor de tema, aberto pelas tres bolinhas da barra.
//
// Existe porque ciclar com o clique so' serve para quem ja sabe a ordem: para
// ir de um tema a outro voce tinha que passar por todos no meio, vendo a
// transicao de 800 ms em cada um. Aqui a lista inteira aparece de uma vez e
// voce salta direto.
//
// Cada linha mostra a PALETA do tema, nao so' o nome — a escolha e' visual, e
// nome de tema ("higuruma", "killua") nao diz nada sobre a cor. As cores vem
// de `rice list --json`, ou seja, dos arquivos .toml de verdade: adicionar um
// tema novo o faz aparecer aqui sem tocar em QML.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property Item anchorItem: null
    property bool open: false

    // Lido do disco ao abrir, nao na inicializacao: assim um tema criado com
    // a sessao no ar aparece na proxima abertura, sem reiniciar o shell.
    property var temas: []

    function toggle() {
        root.open = !root.open;
        if (root.open) lista.running = true;
    }
    function close() { root.open = false; }

    // Existe para o `rice-shot`, que fotografa o shell sem ninguem para
    // clicar. De quebra torna o seletor scriptavel:
    //     qs ipc call tema abrir
    IpcHandler {
        target: "tema"
        function abrir(): void  { root.open = true; lista.running = true; }
        function fechar(): void { root.close(); }
        function toggle(): void { root.toggle(); }
    }

    Process {
        id: lista
        command: [Quickshell.env("HOME") + "/.rice/bin/rice", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.temas = JSON.parse(text);
                } catch (e) {
                    // Lista vazia e' melhor que popup quebrado: o painel abre
                    // dizendo que nao conseguiu ler, e o resto da barra segue.
                    root.temas = [];
                }
            }
        }
    }

    Process { id: aplicar }

    function aplicar_tema(nome) {
        aplicar.command = [Quickshell.env("HOME") + "/.rice/bin/rice", "set", nome];
        aplicar.running = true;
        root.close();
    }

    PopupWindow {
        id: popup
        visible: root.open

        anchor {
            item: root.anchorItem
            // Ancorado pela DIREITA: o indicador fica no canto da barra, e um
            // popup centrado nele sairia da tela.
            rect.x: root.anchorItem ? root.anchorItem.width - popup.implicitWidth : 0
            rect.y: root.anchorItem ? root.anchorItem.height + 12 : 0
        }

        implicitWidth: 268

        // Altura derivada dos DADOS, nao da medida do layout.
        //
        // Amarrar `implicitHeight` do popup ao `implicitHeight` do ColumnLayout
        // que vive DENTRO dele nao funciona: quando a lista de temas chega (um
        // processo assincrono), o popup ja foi dimensionado para a lista vazia
        // e nao volta atras. O sintoma e' um painel de duas linhas com dez itens
        // clipados dentro.
        //
        // 96 = margens (24) + cabecalho (17) + separador (1) + rodape (11) +
        //      espacamentos (24) + a margem de 4 px da placa dos dois lados.
        readonly property int alturaLista:
            Math.min(380, Math.max(38, root.temas.length * 38))
        implicitHeight: popup.alturaLista + 96

        color: "transparent"

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radius
            color: Theme.glass(Theme.surface, 1.13)
            border.width: 1
            border.color: Theme.alpha(Theme.borderFocus, 0.45)

            ColumnLayout {
                id: conteudo
                // NAO use `anchors.fill` aqui. A altura do popup vem do
                // `conteudo.implicitHeight`, e `fill` amarra a altura do
                // ColumnLayout a' do pai — o implicitHeight vira 0 e o popup
                // abre com uma linha so'. Ja aconteceu no TorneioPanel.
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "TEMA"
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                        font.letterSpacing: 1.3
                    }
                    Text {
                        text: root.temas.length + " temas"
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 3
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.border, 0.55)
                }

                ListView {
                    id: view
                    Layout.fillWidth: true
                    // Altura em `implicitHeight`, nao em `Layout.preferredHeight`.
                    // O ColumnLayout soma os implicitHeight dos filhos para
                    // formar o seu — e o implicitHeight de uma ListView (que e'
                    // Flickable) e' ZERO. Com preferredHeight so', a altura do
                    // popup ignorava a lista e o painel abria com duas linhas.
                    implicitHeight: popup.alturaLista
                    Layout.preferredHeight: popup.alturaLista
                    clip: true
                    model: root.temas
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: -1

                    delegate: Rectangle {
                        id: linha
                        required property var modelData

                        readonly property bool atual: Theme.themeName === linha.modelData.name

                        width: view.width
                        height: 36
                        radius: Theme.radiusSm
                        color: linha.atual  ? Theme.alpha(Theme.accent, 0.20)
                             : (m.containsMouse ? Theme.alpha(Theme.overlay, 0.55)
                                                : "transparent")
                        Behavior on color { ColorAnimation { duration: 130 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 9
                            anchors.rightMargin: 10
                            spacing: 10

                            // Amostra da paleta: fundo do tema com as tres cores
                            // de acento por cima. E' o tema em miniatura — dá
                            // para escolher sem ler o nome.
                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 38
                                implicitHeight: 20
                                radius: 6
                                color: linha.modelData.bg
                                border.width: 1
                                border.color: Theme.alpha(Theme.fg, 0.14)

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 3
                                    Repeater {
                                        model: [linha.modelData.accent,
                                                linha.modelData.accent2,
                                                linha.modelData.accent3]
                                        delegate: Rectangle {
                                            required property var modelData
                                            width: 7; height: 7; radius: 3.5
                                            color: modelData
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: linha.modelData.label
                                color: linha.atual ? Theme.fg : Theme.fgDim
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 1
                                font.weight: linha.atual ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                                Behavior on color { ColorAnimation { duration: 130 } }
                            }

                            // Espaco sempre reservado, mesmo sem a marca: sem
                            // isso o nome do tema pula de lugar ao trocar.
                            Text {
                                Layout.alignment: Qt.AlignVCenter
                                text: linha.atual ? "󰄬" : ""
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                horizontalAlignment: Text.AlignHCenter
                                Layout.preferredWidth: 14
                            }
                        }

                        MouseArea {
                            id: m
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.aplicar_tema(linha.modelData.name)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.temas.length === 0
                    text: "não consegui ler os temas"
                    color: Theme.fgFaint
                    font.family: Theme.fontUI
                    font.pixelSize: Theme.fontSize - 2
                    horizontalAlignment: Text.AlignHCenter
                }

                Text {
                    Layout.fillWidth: true
                    text: "roda para ciclar · botão do meio: aleatório"
                    color: Theme.fgFaint
                    font.family: Theme.fontUI
                    font.pixelSize: Theme.fontSize - 4
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}
