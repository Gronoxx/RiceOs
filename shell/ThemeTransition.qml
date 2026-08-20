// Transição entre temas: um círculo que abre do centro da tela.
//
// Sem isto a troca é um crossfade uniforme — correto, mas sem evento. O
// círculo dá direção e origem ao que está acontecendo: a cor nova nasce num
// ponto e toma a tela, em vez de simplesmente aparecer.
//
// Fica na camada de sobreposição, sem capturar clique: é decoração de
// transição, não interface.

import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    id: root

    // Onde o círculo nasce. O centro é o padrão; o ThemeIndicator na barra
    // pode passar a própria posição, para a onda sair de onde você clicou.
    property real originX: 0.5
    property real originY: 0.5

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: win.modelData

            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"

            // A janela fica SEMPRE mapeada, e quem aparece e some é o disco.
            //
            // A versão anterior usava `visible: wave.running`, e isso não
            // funcionava por dois motivos que só aparecem juntos: uma janela
            // não mapeada tem width/height zero, então o raio final calculado
            // no instante do disparo era zero e o disco crescia de nada para
            // nada; e mesmo com o raio certo, mapear uma superfície layer-shell
            // custa alguns quadros — a onda começaria depois de já ter passado.
            visible: true

            WlrLayershell.namespace: "quickshell-transition"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Sem MouseArea e sem foco: a onda nunca rouba um clique.
            mask: Region {}

            // Raio final: a diagonal, para cobrir a tela inteira mesmo com a
            // origem num canto. Vem da tela, não da janela — a tela tem
            // dimensão desde o início.
            readonly property real maxR: Math.hypot(win.screen.width, win.screen.height)

            Item {
                id: front
                property real r: 0

                x: win.width  * root.originX
                y: win.height * root.originY

                // Corpo da onda: a cor nova lavando a tela.
                Rectangle {
                    width: front.r * 2
                    height: front.r * 2
                    x: -front.r
                    y: -front.r
                    radius: front.r
                    color: Theme.accentTarget
                    opacity: body.value
                    visible: opacity > 0.001
                }

                // Aresta da onda: um anel logo à frente do corpo. É o que faz
                // ler como frente de onda avançando, e não como a tela inteira
                // piscando de cor.
                Rectangle {
                    width: front.r * 2
                    height: front.r * 2
                    x: -front.r
                    y: -front.r
                    radius: front.r
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.accent2Target
                    opacity: edge.value
                    visible: opacity > 0.001
                }
            }

            QtObject { id: body; property real value: 0 }
            QtObject { id: edge; property real value: 0 }

            SequentialAnimation {
                id: wave

                ParallelAnimation {
                    // A frente acelera e desacelera: sai rápido e assenta.
                    NumberAnimation {
                        target: front; property: "r"
                        from: 0; to: win.maxR
                        duration: 880; easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        NumberAnimation {
                            target: body; property: "value"
                            from: 0; to: 0.20
                            duration: 150; easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            target: body; property: "value"
                            to: 0; duration: 730; easing.type: Easing.InQuad
                        }
                    }
                    SequentialAnimation {
                        NumberAnimation {
                            target: edge; property: "value"
                            from: 0; to: 0.55
                            duration: 110; easing.type: Easing.OutQuad
                        }
                        NumberAnimation {
                            target: edge; property: "value"
                            to: 0; duration: 770; easing.type: Easing.InQuad
                        }
                    }
                }

                onFinished: front.r = 0
            }

            Connections {
                target: Theme
                // themeName muda uma vez por troca; as cores mudam junto e
                // interpolam por baixo da onda.
                function onThemeNameChanged() { wave.restart(); }
            }
        }
    }
}
