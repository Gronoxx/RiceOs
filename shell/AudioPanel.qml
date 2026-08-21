// Painel de audio com abas.
//
//   SAIDA    volume, dispositivos disponiveis, escolha do padrao
//   APPS     volume por aplicativo
//   ENTRADA  microfone
//   EFEITOS  equalizador e perfis (EasyEffects)
//
// Trocar o dispositivo padrao aqui e' o que permite alternar entre o fone no
// cabo, o transmissor USB e a saida HDMI sem abrir as configuracoes do sistema.

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property Item anchorItem: null
    property bool open: false

    function toggle() { root.open = !root.open; }
    function close() { root.open = false; }

    Process { id: launchEffects; command: ["easyeffects"] }
    Process { id: launchMixer;   command: ["pavucontrol"] }

    // Abrir o painel e' o momento em que a lista de presets e o preset
    // ativo podem ter mudado por fora (a propria interface do EasyEffects,
    // ou uma troca de saida enquanto ele estava fechado).
    onOpenChanged: if (root.open) { Audio.listar(); Audio.consultar(); }

    // Abertura por IPC. Cada monitor tem seu painel, e todos respondem — abrir
    // em duas telas é menos ruim que adivinhar qual delas o usuário olhava.
    Connections {
        target: Audio
        function onPedirAbertura(aba) {
            const abas = ["saida", "apps", "entrada", "efeitos"];
            const i = abas.indexOf((aba || "").toLowerCase());
            if (i >= 0) tabs.current = i;
            root.open = true;
        }
    }

    PopupWindow {
        id: popup
        visible: root.open

        anchor {
            item: root.anchorItem
            rect.x: root.anchorItem ? root.anchorItem.width / 2 - popup.implicitWidth / 2 : 0
            rect.y: root.anchorItem ? root.anchorItem.height + 12 : 0
        }

        implicitWidth: 360
        implicitHeight: Math.min(560, content.implicitHeight + 36)
        color: "transparent"

        Rectangle {
            id: plate
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.radius
            color: Theme.glass(Theme.surface, 1.55)
            border.width: 1
            border.color: Theme.alpha(Theme.border, 0.8)

            // entrada: desliza de cima e assenta
            transform: Translate { id: slide; y: root.open ? 0 : -10 }
            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: content
                // Ancorado nas laterais e no topo, NÃO com `anchors.fill`.
                //
                // Com `fill`, a altura passa a ser ditada pelo pai e o
                // `implicitHeight` do layout deixa de refletir o conteúdo — e o
                // popup, que se dimensiona por ele, nascia curto e cortava a
                // metade de baixo. Verificado fixando a altura à mão: o painel
                // aparecia inteiro, o que provou que o conteúdo estava lá e
                // quem mentia era a medida.
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                // ── abas ────────────────────────────────────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: ["Saida", "Apps", "Entrada", "Efeitos"]

                        delegate: Rectangle {
                            required property string modelData
                            required property int index

                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: Theme.radiusSm
                            color: tabs.current === index
                                   ? Theme.alpha(Theme.accent, 0.18)
                                   : (tabMouse.containsMouse ? Theme.alpha(Theme.overlay, 0.4) : "transparent")

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: tabs.current === index ? Theme.accent : Theme.fgDim
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 1
                                font.weight: tabs.current === index ? Font.DemiBold : Font.Normal
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tabs.current = index
                            }
                        }
                    }
                }

                Item { id: tabs; property int current: 0; implicitHeight: 0 }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Theme.alpha(Theme.border, 0.5)
                }

                // ── conteudo ────────────────────────────────────────────
                StackLayout {
                    id: pilha
                    Layout.fillWidth: true
                    currentIndex: tabs.current

                    // Um StackLayout se dimensiona pelo filho MAIS ALTO, não
                    // pelo visível. Enquanto as três abas tinham altura
                    // parecida ninguém notou; com o mixer, que cresce com o
                    // número de apps, a aba Saída passaria a herdar a altura
                    // dele e ficaria com um vão embaixo.
                    // Deixado no comportamento PADRÃO do StackLayout: ele se
                    // dimensiona pelo filho mais alto, e todas as abas ficam
                    // com essa altura.
                    //
                    // A tentativa de amarrar a altura ao filho ativo — para a
                    // aba curta não herdar a altura da longa — não funcionou:
                    // nem `Layout.preferredHeight` nem `implicitHeight`
                    // derivados de `children[currentIndex]` chegaram até o
                    // popup, e o painel nascia curto cortando metade do
                    // conteúdo. Foi verificado fixando a altura à mão, quando o
                    // painel apareceu inteiro.
                    //
                    // O custo é um vão embaixo nas abas mais curtas. É o
                    // comportamento que o painel já tinha antes das quatro
                    // abas, e é melhor que conteúdo cortado.

                    // SAIDA ------------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        VolumeRow {
                            Layout.fillWidth: true
                            label: "Volume"
                            node: Pipewire.defaultAudioSink
                        }

                        Text {
                            text: "DISPOSITIVOS"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }

                        DeviceList {
                            Layout.fillWidth: true
                            sinks: true
                        }
                    }

                    // APPS -------------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        Text {
                            text: "POR APLICATIVO"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }

                        AppMixer { Layout.fillWidth: true }

                        // Continua aqui, mas agora por um motivo honesto: o
                        // Quickshell LÊ o grafo do PipeWire e não CRIA links,
                        // então mover um aplicativo de uma saída para outra é
                        // impossível de dentro do shell. Este botão deixou de
                        // ser redundante e virou a porta para a única coisa
                        // que só ele faz.
                        PanelButton {
                            Layout.fillWidth: true
                            text: "Rotear apps entre saidas"
                            icon: "󰓃"
                            onActivated: { launchMixer.running = true; root.close(); }
                        }
                    }

                    // ENTRADA ----------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        VolumeRow {
                            Layout.fillWidth: true
                            label: "Microfone"
                            node: Pipewire.defaultAudioSource
                        }

                        Text {
                            text: "ENTRADAS"
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            font.letterSpacing: 1.2
                        }

                        DeviceList {
                            Layout.fillWidth: true
                            sinks: false
                        }
                    }

                    // EFEITOS ----------------------------------------------
                    ColumnLayout {
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: "PERFIL DE SOM"
                                color: Theme.fgFaint
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 3
                                font.letterSpacing: 1.2
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: Audio.rotulo
                                color: Theme.fgDim
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 3
                                elide: Text.ElideRight
                                Layout.maximumWidth: 170
                            }
                        }

                        // Os presets vem do disco, nao de `easyeffects -p` —
                        // essa flag trava quando nao ha' instancia viva.
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: Audio.presets

                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool ativo: Audio.presetAtual === modelData

                                    implicitWidth: rotuloPreset.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 13
                                    color: ativo ? Theme.alpha(Theme.accent, 0.20)
                                                 : (presetMouse.containsMouse
                                                    ? Theme.alpha(Theme.overlay, 0.45)
                                                    : Theme.alpha(Theme.overlay, 0.22))
                                    border.width: 1
                                    border.color: ativo ? Theme.alpha(Theme.accent, 0.55)
                                                        : Theme.alpha(Theme.border, 0.5)
                                    Behavior on color { ColorAnimation { duration: 150 } }

                                    Text {
                                        id: rotuloPreset
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: parent.ativo ? Theme.accent : Theme.fgDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: Theme.fontSize - 2
                                        font.weight: parent.ativo ? Font.DemiBold : Font.Normal
                                    }

                                    MouseArea {
                                        id: presetMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Audio.aplicar(modelData)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "O perfil troca sozinho ao mudar de saida. "
                                + "Use o desligar abaixo para comparar com e sem efeito."
                            color: Theme.fgFaint
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 3
                            wrapMode: Text.WordWrap
                        }

                        // O A/B e' o que converge o equalizador: os numeros do
                        // preset vem da assinatura publicada do modelo, nao de
                        // medicao deste fone nesta cadeia de sinal.
                        PanelButton {
                            Layout.fillWidth: true
                            text: "Desligar efeitos (comparar)"
                            icon: "󰓃"
                            onActivated: Audio.alternarBypass()
                        }

                        PanelButton {
                            Layout.fillWidth: true
                            text: "Marcar este volume como referencia"
                            icon: "󰕾"
                            onActivated: Audio.marcarReferencia()
                        }

                        PanelButton {
                            Layout.fillWidth: true
                            text: "Ajuste fino (EasyEffects)"
                            icon: "󰺢"
                            onActivated: { launchEffects.running = true; root.close(); }
                        }
                    }
                }
            }
        }
    }
}
