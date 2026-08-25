// Indicador do tema ativo — e' por onde se escolhe o tema.
//
// As tres bolinhas sao a paleta do tema em miniatura: elas mesmas mudam de
// cor na troca, entao o indicador nunca fica desatualizado por construcao.
//
// Clique abre a LISTA. Antes o clique ciclava para o proximo, o que so' serve
// para quem ja sabe a ordem: para chegar num tema especifico voce atravessava
// todos os do meio, com 800 ms de transicao em cada um. Ciclar continua
// existindo na roda do mouse — gesto continuo para acao continua; o clique,
// que e' discreto, ficou com a escolha discreta.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    implicitWidth: row.implicitWidth + 12
    implicitHeight: Theme.barHeight - 12

    Process { id: nextTheme;   command: [Quickshell.env("HOME") + "/.rice/bin/rice", "next"] }
    Process { id: prevTheme;   command: [Quickshell.env("HOME") + "/.rice/bin/rice", "prev"] }
    Process { id: randomTheme; command: [Quickshell.env("HOME") + "/.rice/bin/rice", "random"] }

    // A onda de transicao nasce onde o dedo tocou, nao no centro fixo.
    function ondaDaqui(x, y) {
        const p = root.mapToGlobal(x, y);
        if (typeof themeWave !== "undefined" && root.Window.window) {
            themeWave.originX = p.x / Math.max(1, root.Window.window.screen.width);
            themeWave.originY = p.y / Math.max(1, root.Window.window.screen.height);
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: picker.open          ? Theme.alpha(Theme.accent,  0.20)
             : (mouse.containsMouse ? Theme.alpha(Theme.overlay, 0.50)
                                    : "transparent")
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Repeater {
            model: [Theme.accent, Theme.accent2, Theme.accent3]

            delegate: Rectangle {
                required property var modelData
                required property int index

                implicitWidth: 7
                implicitHeight: 7
                radius: 3.5
                color: modelData

                Behavior on color { ColorAnimation { duration: Theme.transition } }

                // Onda ao trocar de tema: as bolinhas sobem em sequencia.
                SequentialAnimation on y {
                    id: wave
                    running: false
                    PauseAnimation { duration: index * 60 }
                    NumberAnimation { to: -4; duration: 140; easing.type: Easing.OutCubic }
                    NumberAnimation { to: 0;  duration: 240; easing.type: Easing.OutBounce }
                }

                Connections {
                    target: Theme
                    function onThemeNameChanged() { wave.restart(); }
                }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton

        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.MiddleButton) {
                root.ondaDaqui(mouseEvent.x, mouseEvent.y);
                randomTheme.running = true;
            } else {
                picker.toggle();
            }
        }

        onWheel: wheelEvent => {
            root.ondaDaqui(wheelEvent.x, wheelEvent.y);
            if (wheelEvent.angleDelta.y > 0) prevTheme.running = true;
            else                             nextTheme.running = true;
        }
    }

    ToolTipBubble {
        visible: mouse.containsMouse && !picker.open
        text: Theme.themeLabel + "  ·  clique para escolher"
    }

    ThemePicker {
        id: picker
        anchorItem: root
    }
}
