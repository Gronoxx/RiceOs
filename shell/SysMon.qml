// CPU, memória e GPU na barra.
//
// A medição não mora aqui: mora no singleton `SysStats`. Este arquivo é só a
// vista. A razão é que a barra é instanciada uma vez por monitor, e antes disso
// dois monitores rodavam dois `nvidia-smi` a cada 5 segundos para chegar ao
// mesmo número — além de o `Wallpaper.qml` não conseguir enxergar a leitura
// para pausar o shader sob carga.

import Quickshell
import QtQuick
import QtQuick.Layouts

// Item externo em vez de RowLayout na raiz: o MouseArea e o balao de dica
// precisam de anchors, e ancorar dentro de um layout e' comportamento
// indefinido no Qt Quick.
Item {
    id: root

    implicitWidth: metrics.implicitWidth
    implicitHeight: metrics.implicitHeight

    component Metric: RowLayout {
        id: metric
        property string glyph: ""
        property real value: 0
        property string suffix: "%"
        property color warnColor: Theme.warning
        property real warnAt: 0.85

        spacing: 6

        Text {
            text: metric.glyph
            color: Theme.fgFaint
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
        }

        Text {
            text: Math.round(metric.value * 100) + metric.suffix
            color: metric.value >= metric.warnAt ? metric.warnColor : Theme.fgDim
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            horizontalAlignment: Text.AlignRight
            Layout.preferredWidth: 36
            Behavior on color { ColorAnimation { duration: 300 } }
        }
    }

    RowLayout {
        id: metrics
        anchors.centerIn: parent
        spacing: 14

        Metric { glyph: "󰻠"; value: SysStats.cpuUsage }
        Metric { glyph: "󰍛"; value: SysStats.memUsage; warnAt: 0.90 }
        Metric { glyph: "󰢮"; value: SysStats.gpuUsage / 100; warnAt: 0.90 }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: "GPU " + SysStats.gpuUsage + "% · " + SysStats.gpuTemp + "°C"
              + (SysStats.gpuOcupada ? "\nsob carga — papel de parede pausado" : "")
        maxWidth: SysStats.gpuOcupada ? 260 : 0
    }
}
