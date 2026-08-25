// Notificacoes.
//
// Substitui o mako quando o shell esta rodando. Entram deslizando da direita,
// empilham no canto superior e somem sozinhas — exceto as criticas, que ficam
// ate voce dispensar.

import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import QtQuick
import QtQuick.Layouts

Scope {
    id: root

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true
        actionsSupported: true

        // SEM ISTO NADA APARECE NA TELA.
        //
        // No Quickshell, receber a notificacao e' uma coisa e GUARDA-LA e' outra.
        // Toda notificacao chega por este sinal com `tracked = false`, e some no
        // instante seguinte; `trackedNotifications` — que e' o modelo do Repeater
        // la' embaixo — so' recebe quem for marcado aqui. O padrao existe para
        // que um shell possa filtrar spam antes de mostrar.
        //
        // O defeito ficou ESCONDIDO desde que este arquivo foi escrito: enquanto
        // o Plasma esteve vivo, o plasmashell era o dono do
        // org.freedesktop.Notifications (quem registra primeiro leva), entao o
        // nosso servidor nunca recebeu uma notificacao sequer para exibir. So'
        // apareceu em 24/08/2026, no primeiro boot sem Plasma: o nome D-Bus era
        // nosso, `notify-send` retornava com sucesso, e a tela continuava vazia.
        onNotification: function (notificacao) {
            notificacao.tracked = true;
        }
    }

    PanelWindow {
        id: window

        anchors { top: true; right: true }
        margins { top: Theme.barHeight + 22; right: 14 }

        implicitWidth: 380
        implicitHeight: Math.max(1, column.implicitHeight)
        color: "transparent"

        // Sem zona exclusiva: as notificacoes flutuam SOBRE as janelas em vez
        // de empurra-las, senao o layout inteiro dancaria a cada aviso.
        exclusiveZone: 0
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "quickshell-notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        visible: server.trackedNotifications.values.length > 0

        ColumnLayout {
            id: column
            anchors.right: parent.right
            anchors.top: parent.top
            width: parent.width
            spacing: 8

            Repeater {
                model: server.trackedNotifications

                delegate: Rectangle {
                    id: card
                    required property var modelData

                    readonly property bool critical:
                        modelData.urgency === NotificationUrgency.Critical

                    Layout.fillWidth: true
                    implicitHeight: cardContent.implicitHeight + 24
                    radius: Theme.radius
                    color: Theme.glass(Theme.surface, 1.1)
                    border.width: 1
                    border.color: card.critical
                                  ? Theme.alpha(Theme.error, 0.9)
                                  : Theme.alpha(Theme.border, 0.8)

                    Behavior on border.color { ColorAnimation { duration: 250 } }

                    // Barra de acento na lateral esquerda: cor por urgencia.
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        anchors.margins: 6
                        width: 3
                        radius: 1.5
                        color: card.critical ? Theme.error
                             : (card.modelData.urgency === NotificationUrgency.Low
                                ? Theme.fgFaint : Theme.accent)
                        Behavior on color { ColorAnimation { duration: Theme.transition } }
                    }

                    // entrada: desliza da direita
                    transform: Translate { id: slideIn; x: 40 }
                    opacity: 0

                    Component.onCompleted: enterAnim.start()

                    ParallelAnimation {
                        id: enterAnim
                        NumberAnimation {
                            target: slideIn; property: "x"; to: 0
                            duration: 320; easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: card; property: "opacity"; to: 1
                            duration: 260
                        }
                    }

                    ColumnLayout {
                        id: cardContent
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 14
                        anchors.topMargin: 12
                        anchors.bottomMargin: 12
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.summary
                                color: Theme.fg
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 1
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                text: card.modelData.appName
                                color: Theme.fgFaint
                                font.family: Theme.fontUI
                                font.pixelSize: Theme.fontSize - 3
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: card.modelData.body.length > 0
                            text: card.modelData.body
                            color: Theme.fgDim
                            font.family: Theme.fontUI
                            font.pixelSize: Theme.fontSize - 2
                            wrapMode: Text.WordWrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: card.modelData.dismiss()
                    }

                    // As criticas nao expiram sozinhas.
                    Timer {
                        running: !card.critical
                        interval: card.modelData.expireTimeout > 0
                                  ? card.modelData.expireTimeout : 6000
                        onTriggered: card.modelData.expire()
                    }
                }
            }
        }
    }
}
