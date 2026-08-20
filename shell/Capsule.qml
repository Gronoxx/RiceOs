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
    property int hpad: 14
    property bool interactive: false

    implicitWidth: inner.implicitWidth + root.hpad * 2
    implicitHeight: Theme.barHeight - 12

    radius: height / 2

    // Fundo com corpo suficiente para a peça existir sobre o wallpaper animado.
    // A 0.30 anterior a cápsula sumia contra fundos claros do shader e a barra
    // voltava a ler como ícones soltos — que é justamente o que ela evita.
    color: Theme.alpha(Theme.overlay, hover.hovered && interactive ? 0.60 : 0.42)
    Behavior on color { ColorAnimation { duration: 150 } }

    // Contorno de um pixel. Sozinho parece detalhe supérfluo; na prática é ele
    // que dá borda definida à peça em vez de deixá-la esfumaçar no fundo.
    border.width: 1
    border.color: Theme.alpha(Theme.fg, 0.07)

    // Fio de luz no topo. É o que separa "vidro" de "papel": superfície
    // translúcida pega luz na aresta superior, superfície opaca não.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: parent.radius * 0.6
        anchors.rightMargin: parent.radius * 0.6
        anchors.topMargin: 1
        height: 1
        color: Theme.alpha(Theme.fg, 0.10)
    }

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
