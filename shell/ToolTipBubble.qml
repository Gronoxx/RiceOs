// Balao de dica compartilhado pelos modulos da barra.
//
// Nao usa PopupWindow: como fica logo abaixo da barra e nao precisa receber
// foco nem clique, um Item posicionado custa muito menos.

import QtQuick

Item {
    id: root

    property string text: ""
    property alias bubbleVisible: root.visible

    visible: false
    anchors.top: parent ? parent.bottom : undefined
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    anchors.topMargin: 10
    z: 100

    implicitWidth: plate.width
    implicitHeight: plate.height

    Rectangle {
        id: plate
        width: label.implicitWidth + 18
        height: label.implicitHeight + 10
        radius: Theme.radiusSm
        color: Theme.glass(Theme.surfaceAlt, 1.05)
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.7)

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }
    }

    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
}
