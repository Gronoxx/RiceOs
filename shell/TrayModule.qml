// Bandeja do sistema.
//
// Sem isto, todo aplicativo que "minimiza para a bandeja" simplesmente some —
// Steam, clientes de mensagem, sincronizadores. O usuário fecha a janela
// achando que encerrou o programa, e ele continua rodando invisível.

import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    spacing: 7

    Repeater {
        model: SystemTray.items

        delegate: Item {
            id: entry
            required property var modelData

            implicitWidth: 19
            implicitHeight: 19
            Layout.alignment: Qt.AlignVCenter

            Image {
                id: icon
                anchors.fill: parent
                source: entry.modelData.icon || ""
                sourceSize.width: 19
                sourceSize.height: 19
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                opacity: iconMouse.containsMouse ? 1 : 0.82
                Behavior on opacity { NumberAnimation { duration: 130 } }

                scale: iconMouse.pressed ? 0.88 : 1.0
                Behavior on scale { NumberAnimation { duration: 110 } }
            }

            // Alguns aplicativos não entregam ícone reconhecível pelo tema;
            // a inicial evita um buraco na barra.
            Rectangle {
                anchors.fill: parent
                visible: icon.status !== Image.Ready
                radius: 4
                color: Theme.alpha(Theme.overlay, 0.6)
                Text {
                    anchors.centerIn: parent
                    text: (entry.modelData.title || "?").charAt(0).toUpperCase()
                    color: Theme.fgDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }

            MouseArea {
                id: iconMouse
                anchors.fill: parent
                anchors.margins: -3
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                onClicked: mouseEvent => {
                    const item = entry.modelData;
                    if (mouseEvent.button === Qt.LeftButton) {
                        // onlyMenu: o app não tem ação de clique, só menu.
                        if (item.onlyMenu) item.display(entry, 0, 0);
                        else item.activate();
                    } else if (mouseEvent.button === Qt.RightButton) {
                        item.display(entry, 0, 0);
                    } else {
                        item.secondaryActivate();
                    }
                }

                onWheel: wheelEvent => {
                    entry.modelData.scroll(wheelEvent.angleDelta.y, false);
                }
            }

            ToolTipBubble {
                visible: iconMouse.containsMouse
                text: entry.modelData.tooltipTitle || entry.modelData.title || ""
            }
        }
    }

    // Separador só aparece quando há algo na bandeja.
    Rectangle {
        visible: SystemTray.items && SystemTray.items.values.length > 0
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: 1
        implicitHeight: 14
        color: Theme.alpha(Theme.border, 0.8)
    }
}
