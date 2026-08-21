// Bancada de visualizacao dos componentes internos.
//
// Existe porque o Hyprland aninhado nao renderiza neste ambiente (o KWin nao
// entrega frame callbacks a janela do compositor filho, entao grim e
// wf-recorder esperam um frame que nunca chega). Aqui os mesmos componentes
// rodam numa FloatingWindow comum, que o Qt desenha em X11 — e o Xvfb permite
// fotografar sem tocar na sessao do usuario.
//
//   Xvfb :99 & QT_QPA_PLATFORM=xcb qs -p ~/.rice/shell/preview.qml
//
// Nao entra na sessao real: o shell de verdade e' ~/.rice/shell/shell.qml.

import Quickshell
import QtQuick
import QtQuick.Layouts


ShellRoot {
    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 860
        color: Theme.bg

        // Fundo com o mesmo gradiente do ambiente, para julgar contraste real.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.bg }
                GradientStop { position: 1.0; color: Theme.mix(Theme.bg, Theme.accent, 0.12) }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 26
            spacing: 22

            Text {
                text: "tema ativo: " + Theme.themeLabel
                color: Theme.fg
                font.pixelSize: 15
                font.family: Theme.fontUI
            }

            // As capsulas da barra, no tamanho real.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Theme.barHeight
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    spacing: Theme.gap

                    Capsule {
                        RowLayout {
                            spacing: 8
                            AppsButton {}
                            ThemeIndicator {}
                        }
                    }

                    Capsule { Clock {} }

                    Capsule {
                        RowLayout {
                            spacing: 10
                            Workspaces {}
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Capsule {
                        RowLayout {
                            spacing: 12
                            SysMon {}
                            AudioModule {}
                            NetworkModule {}
                            BluetoothModule {}
                        }
                    }
                }
            }

            // Estados que so' existem sob o mouse. O rice-shot fotografa a
            // composicao real em layer-shell, mas nao move ponteiro — entao
            // dica de ferramenta e' aqui que se confere.
            Text {
                text: "dica do modulo da tese, forcada visivel:"
                color: Theme.fgDim
                font.family: Theme.fontUI
                font.pixelSize: Theme.fontSize - 1
            }

            Item {
                Layout.preferredHeight: 200
                Layout.fillWidth: true

                Capsule {
                    id: capTese
                    x: 60
                    y: 0
                    ThesisModule { id: teseDemo }
                }

                ToolTipBubble {
                    parent: capTese
                    bubbleVisible: true
                    maxWidth: 320
                    text: teseDemo.dica
                }
            }

            Item { Layout.fillHeight: true; Layout.fillWidth: true }
        }
    }
}
