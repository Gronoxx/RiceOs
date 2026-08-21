// Balao de dica compartilhado pelos modulos da barra.
//
// Nao usa PopupWindow: como fica logo abaixo da barra e nao precisa receber
// foco nem clique, um Item posicionado custa muito menos.

import QtQuick

Item {
    id: root

    property string text: ""
    property alias bubbleVisible: root.visible

    // Teto de largura, em pixels. Zero mantem o comportamento historico: uma
    // linha so', tao larga quanto o texto pedir.
    //
    // Existe para os modulos de varias linhas — o da tese fica perto da borda
    // direita e uma dica longa sairia da tela. Com teto, o texto quebra.
    property int maxWidth: 0

    visible: false
    anchors.top: parent ? parent.bottom : undefined
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    anchors.topMargin: 10
    z: 100

    implicitWidth: plate.width
    implicitHeight: plate.height

    Rectangle {
        id: plate

        // `implicitWidth` de um Text e' a largura que ele teria SEM quebra,
        // mesmo com wrapMode ligado — nao depende da largura atribuida. Por
        // isso da' para derivar a largura daqui sem criar ciclo de binding.
        readonly property int textW: root.maxWidth > 0
            ? Math.min(label.implicitWidth, root.maxWidth)
            : label.implicitWidth

        width: plate.textW + 18
        height: label.implicitHeight + 10
        radius: Theme.radiusSm
        color: Theme.glass(Theme.surfaceAlt, 1.05)
        border.width: 1
        border.color: Theme.alpha(Theme.border, 0.7)

        Text {
            id: label
            anchors.centerIn: parent
            width: plate.textW
            text: root.text
            color: Theme.fg
            font.family: Theme.fontUI
            font.pixelSize: Theme.fontSize - 1
            wrapMode: root.maxWidth > 0 ? Text.WordWrap : Text.NoWrap
            lineHeight: root.maxWidth > 0 ? 1.25 : 1.0
        }
    }

    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
}
