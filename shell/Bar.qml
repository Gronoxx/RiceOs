// A barra.
//
// Layout em tres blocos: workspaces a esquerda, janela ativa no centro,
// status a direita. O fundo e' vidro — a mesma opacidade do Ghostty, vinda do
// bloco [glass] do tema — e o blur real quem entrega e' o compositor, via
// layerrule no hyprland.lua.

import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts

PanelWindow {
    id: bar

    // Entregue pelo Variants em shell.qml — um item de Quickshell.screens.
    required property var modelData
    screen: bar.modelData

    // A barra flutua: margens em volta e cantos arredondados, em vez de colar
    // nas bordas. Isso deixa o wallpaper respirar por tras dela.
    readonly property int sideMargin: 10
    readonly property int topMargin: 8

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: bar.topMargin
        left: bar.sideMargin
        right: bar.sideMargin
    }

    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight + bar.topMargin + 4
    color: "transparent"

    WlrLayershell.namespace: "quickshell-bar"
    WlrLayershell.layer: WlrLayer.Top

    Rectangle {
        id: plate
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.glass(Theme.surface)
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.6)

        // Fio de luz no topo: um unico pixel do acento, com 12% de opacidade.
        // E' o que da' relevo a placa sem precisar de sombra falsa.
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right }
            anchors.margins: Theme.radius
            height: 1
            color: Theme.alpha(Theme.accent, 0.12)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.padding
            anchors.rightMargin: Theme.padding
            spacing: Theme.gap

            // ── esquerda: identidade e navegação ────────────────────────
            AppsButton {
                Layout.alignment: Qt.AlignVCenter
            }

            Capsule {
                Layout.alignment: Qt.AlignVCenter
                spacing: 7
                Workspaces {}
            }

            Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }

            // ── centro: o que está aberto ───────────────────────────────
            TaskBar {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: bar.width * 0.42
            }

            Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }

            // ── direita: estado, agrupado por assunto ───────────────────
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 7

                MediaModule {}

                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    visible: SystemTray.items && SystemTray.items.values.length > 0
                    TrayModule {}
                }

                // O torneio encosta na tese, e não no SysMon, porque é a
                // ferramenta que ataca justamente o número que a tese mostra:
                // as decisões abertas. Lidos juntos, um explica o outro.
                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    TorneioModule {}
                }

                // A tese vem ANTES do SysMon de propósito. Encostada nos números
                // de CPU e GPU, a contagem de decisões leria como mais uma
                // métrica de máquina; separada, ela lê como o que é — estado do
                // trabalho, não do hardware.
                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    visible: tese.dados !== null
                    ThesisModule { id: tese }
                }

                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    SysMon {}
                }

                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    spacing: 9
                    NetworkModule {}
                    BluetoothModule {}
                    AudioModule {}
                }

                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    spacing: 9
                    ThemeIndicator {}
                    Clock {}
                }

                // Energia por último, na ponta. É onde todo desktop põe o
                // controle de sessão, e é a primeira coisa que a mão procura
                // quando quer desligar. Cápsula própria de propósito: é o único
                // controle destrutivo da barra e não deve encostar no relógio.
                Capsule {
                    Layout.alignment: Qt.AlignVCenter
                    interactive: true
                    hpad: 9
                    PowerButton {}
                }
            }
        }
    }
}
