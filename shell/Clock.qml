// Relogio. A hora em destaque, a data em tom apagado ao lado — hierarquia
// por peso e cor, sem separador.

import Quickshell
import QtQuick
import QtQuick.Layouts

RowLayout {
    id: root
    spacing: 6

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Text {
        text: Qt.formatDateTime(clock.date, "ddd dd")
        color: Theme.fgFaint
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
        Behavior on color { ColorAnimation { duration: Theme.transition } }
    }

    Text {
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.fg
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.weight: Font.DemiBold
        Behavior on color { ColorAnimation { duration: Theme.transition } }
    }
}
