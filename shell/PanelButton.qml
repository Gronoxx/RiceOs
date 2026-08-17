// Botao dos paineis. Reage ao hover e ao clique com movimento, nao so' cor.

import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    property string text: ""
    property string icon: ""
    signal activated()

    implicitHeight: 32
    radius: Theme.radiusSm
    color: mouse.pressed
           ? Theme.alpha(Theme.accent, 0.28)
           : (mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.55) : Theme.alpha(Theme.overlay, 0.28))

    Behavior on color { ColorAnimation { duration: 130 } }

    scale: mouse.pressed ? 0.975 : 1.0
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 9

        Text {
            visible: root.icon.length > 0
            text: root.icon
            color: mouse.containsMouse ? Theme.accent : Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize + 1
            Behavior on color { ColorAnimation { duration: 130 } }
        }

        Text {
            Layout.fillWidth: true
            text: root.text
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
