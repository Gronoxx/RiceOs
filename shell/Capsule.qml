// Cápsula: agrupa módulos relacionados num objeto só.
//
// Uma fileira de ícones soltos lê como "coisas espalhadas". Agrupados com
// fundo próprio, a barra ganha estrutura — o olho encontra blocos, não itens.
//
// Cuidado de layout: medir a largura pelo conteúdo E centrar o conteúdo no
// pai cria dependência circular, e o Qt Quick resolve isso silenciosamente
// colapsando o item. Aqui o RowLayout é ancorado às bordas com margem fixa, e
// a largura vem do implicitWidth dele — sem ciclo.

import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    default property alias content: inner.data
    property int spacing: 10
    property int hpad: 11
    property bool interactive: false

    implicitWidth: inner.implicitWidth + root.hpad * 2
    implicitHeight: Theme.barHeight - 12

    radius: height / 2
    color: Theme.alpha(Theme.overlay, hover.hovered && interactive ? 0.55 : 0.30)
    Behavior on color { ColorAnimation { duration: 150 } }

    RowLayout {
        id: inner
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.hpad
        anchors.rightMargin: root.hpad
        spacing: root.spacing
    }

    HoverHandler { id: hover; enabled: root.interactive }
}
