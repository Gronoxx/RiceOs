// CPU, memoria e GPU.
//
// Le /proc diretamente em vez de chamar um processo a cada segundo — a barra
// nao pode ser o que esquenta a maquina. A GPU vem do nvidia-smi, que e' um
// processo, entao roda a cada 5s e nao a cada 2s.

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

// Item externo em vez de RowLayout na raiz: o MouseArea e o balao de dica
// precisam de anchors, e ancorar dentro de um layout e' comportamento
// indefinido no Qt Quick.
Item {
    id: root

    implicitWidth: metrics.implicitWidth
    implicitHeight: metrics.implicitHeight

    property real cpuUsage: 0
    property real memUsage: 0
    property int  gpuUsage: 0
    property int  gpuTemp: 0

    property var lastCpu: null

    FileView { id: statFile;    path: "/proc/stat";    blockLoading: true }
    FileView { id: meminfoFile; path: "/proc/meminfo"; blockLoading: true }

    Process {
        id: gpuProbe
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu",
                  "--format=csv,noheader,nounits"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(",");
                if (parts.length >= 2) {
                    root.gpuUsage = parseInt(parts[0]) || 0;
                    root.gpuTemp  = parseInt(parts[1]) || 0;
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: gpuProbe.running = true
    }

    function sample() {
        // ── CPU: delta entre duas leituras de /proc/stat ──────────────
        statFile.reload();
        const line = statFile.text().split("\n")[0];
        if (line && line.startsWith("cpu ")) {
            const v = line.trim().split(/\s+/).slice(1).map(Number);
            const idle = v[3] + (v[4] || 0);
            const total = v.reduce((a, b) => a + b, 0);
            if (root.lastCpu) {
                const dTotal = total - root.lastCpu.total;
                const dIdle  = idle - root.lastCpu.idle;
                if (dTotal > 0) root.cpuUsage = Math.max(0, Math.min(1, 1 - dIdle / dTotal));
            }
            root.lastCpu = { total: total, idle: idle };
        }

        // ── memoria: usada = total - disponivel ───────────────────────
        meminfoFile.reload();
        const mem = meminfoFile.text();
        const total = /MemTotal:\s+(\d+)/.exec(mem);
        const avail = /MemAvailable:\s+(\d+)/.exec(mem);
        if (total && avail) {
            root.memUsage = 1 - (parseInt(avail[1]) / parseInt(total[1]));
        }
    }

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

        Metric { glyph: "󰻠"; value: root.cpuUsage }
        Metric { glyph: "󰍛"; value: root.memUsage; warnAt: 0.90 }
        Metric { glyph: "󰢮"; value: root.gpuUsage / 100; warnAt: 0.90 }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
    }

    ToolTipBubble {
        visible: mouse.containsMouse
        text: "GPU " + root.gpuUsage + "% · " + root.gpuTemp + "°C"
    }
}
