// Tela de atalhos.
//
// Aparece SOZINHA na primeira vez que o Hyprland sobe, porque um compositor
// sem barra de menu nao tem como se explicar — e ficar preso numa tela que
// nao responde a nada e' a pior primeira impressao possivel.
//
// Depois disso, so' aparece quando chamada: Super+barra ou Super+H.

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    property bool open: false

    function toggle() { root.open = !root.open; }
    function show() { root.open = true; }
    function hide() { root.open = false; }

    IpcHandler {
        target: "help"
        function toggle(): void { root.toggle(); }
        function show(): void { root.show(); }
    }

    // Na primeira execucao abre sozinha; depois grava a marca e nao insiste.
    FileView {
        id: seenMark
        path: Quickshell.env("HOME") + "/.rice/state/help-seen"
        printErrors: false
        onLoaded: root.open = false
        onLoadFailed: {
            root.open = true;
            setText("visto\n");
        }
    }

    readonly property var groups: [
        {
            title: "essencial",
            keys: [
                ["o dock, embaixo",   "apps fixados e janelas abertas"],
                ["Super + Espaço",    "TODOS os aplicativos, com busca"],
                ["Super + R",         "abrir pelo nome, numa linha só"],
                ["Super + Enter",     "abrir o terminal"],
                ["Alt + Tab",         "trocar de janela"],
                ["Super + Q",         "fechar a janela atual"],
                ["Super + Esc",       "VOLTAR para a sessao do Plasma"],
            ]
        },
        {
            title: "o ambiente",
            keys: [
                ["Super + ,",         "configurações (tema, monitor, som)"],
                ["Super + X",         "menu de energia"],
                ["Super + T",         "próximo tema"],
                ["as 3 bolinhas, na barra", "escolher o tema numa lista"],
                ["Super + D",         "torneio de IAs — deliberar uma decisão"],
                ["Super + A",         "Jarvis — perguntar por texto"],
                ["Super + V",         "Jarvis — segure e fale"],
            ]
        },
        {
            title: "janelas",
            keys: [
                ["arraste com o mouse", "mover — elas são soltas por padrão"],
                ["Super + G",         "organizar todas em grade"],
                ["Super + Shift + G", "soltar todas de novo"],
                ["Super + F",         "tela cheia"],
                ["Super + 1 a 0",     "trocar de área de trabalho"],
            ]
        },
        {
            title: "outros",
            keys: [
                ["Super + E",         "gerenciador de arquivos"],
                ["Super + C",         "histórico de copiar/colar"],
                ["Super + L",         "bloquear a tela"],
                ["Super + Shift + S", "PRINT — recortar e anotar"],
                ["Super + Shift + Print", "print para arquivo (o caminho vai pro clipboard)"],
                ["Super + H",         "abrir esta ajuda de novo"],
            ]
        },
    ]

    PanelWindow {
        visible: root.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "quickshell-help"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.bgAlt, 0.72)
            MouseArea { anchors.fill: parent; onClicked: root.hide() }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(860, parent.width - 80)
            implicitHeight: body.implicitHeight + 44
            radius: Theme.radius + 6
            color: Theme.glass(Theme.surface, 1.15)
            border.width: 1
            border.color: Theme.alpha(Theme.borderFocus, 0.5)

            opacity: root.open ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: body
                anchors.fill: parent
                anchors.margins: 22
                spacing: 16

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: "atalhos"
                        color: Theme.fg
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize + 7
                        font.weight: Font.Bold
                    }
                    Text {
                        text: "Esc fecha"
                        color: Theme.fgFaint
                        font.family: Theme.fontUI
                        font.pixelSize: Theme.fontSize - 1
                    }
                }

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.alpha(Theme.border, 0.6) }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 34
                    rowSpacing: 18

                    Repeater {
                        model: root.groups
                        delegate: ColumnLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: 5

                            Text {
                                text: modelData.title.toUpperCase()
                                color: Theme.accent
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 3
                                font.letterSpacing: 1.4
                                font.weight: Font.DemiBold
                            }

                            Repeater {
                                model: modelData.keys
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 12

                                    Rectangle {
                                        Layout.preferredWidth: 176
                                        implicitHeight: 22
                                        radius: Theme.radiusSm - 2
                                        color: Theme.alpha(Theme.overlay, 0.55)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData[0]
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize - 2
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData[1]
                                        color: Theme.fgDim
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            focus: root.open
            Keys.onEscapePressed: root.hide()
            Keys.onPressed: event => { if (event.key === Qt.Key_Q) root.hide(); }
        }
    }
}
