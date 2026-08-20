// A barra.
//
// Layout em tres blocos: workspaces a esquerda, janela ativa no centro,
// status a direita. O fundo e' vidro — a mesma opacidade do Ghostty, vinda do
// bloco [glass] do tema — e o blur real quem entrega e' o compositor, via
// layerrule no hyprland.lua.

import Quickshell
import Quickshell.Wayland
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

            // ── esquerda ────────────────────────────────────────────────
            AppsButton {
                Layout.alignment: Qt.AlignVCenter
            }

            Workspaces {
                Layout.alignment: Qt.AlignVCenter
            }

            Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }

            // ── centro ──────────────────────────────────────────────────
            // Com janelas flutuantes, saber o titulo da ativa importa menos
            // que ver TUDO que esta aberto e poder clicar.
            TaskBar {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: bar.width * 0.46
            }

            Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }

            // ── direita ─────────────────────────────────────────────────
            RowLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: Theme.gap + 2

                TrayModule {}
                MediaModule {}
                SysMon {}
                NetworkModule {}
                BluetoothModule {}
                AudioModule {}
                ThemeIndicator {}
                Clock {}
            }
        }
    }
}
