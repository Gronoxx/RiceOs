pragma Singleton

// Estado da máquina: CPU, memória e GPU, medidos uma vez só.
//
// POR QUE ISTO É SINGLETON
// A `Bar` é instanciada dentro de `Variants { model: Quickshell.screens }`, ou
// seja, uma por monitor. Enquanto a leitura morava no `SysMon`, dois monitores
// significavam **dois `nvidia-smi` a cada 5 segundos** e duas leituras de
// /proc — trabalho duplicado para produzir exatamente o mesmo número. Aqui a
// medição acontece uma vez e todos os interessados leem daqui.
//
// O segundo interessado é o `Wallpaper.qml`: ele precisa saber se a GPU está
// ocupada para pausar o shader, e não tinha como enxergar um `SysMon` que era
// um Item comum dentro da barra.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property real cpuUsage: 0
    property real memUsage: 0
    property int  gpuUsage: 0
    property int  gpuTemp: 0

    property var lastCpu: null

    // ── GPU ocupada, com histerese ──────────────────────────────────────────
    // Contada em AMOSTRAS, não em milissegundos: o intervalo já é conhecido
    // (5 s), e contar amostras torna a regra legível sem aritmética de tempo.
    //
    // O vão entre 70 e 55 não é arbitrário. O próprio shader do papel de parede
    // consome de 3 a 7% de GPU — com limiares iguais, pausar derrubaria a
    // leitura abaixo do limiar, o que despausaria, o que a subiria de novo:
    // oscilação a cada 5 segundos, pior do que nunca pausar. Quinze pontos de
    // folga garantem que a contribuição do shader não atravesse o vão sozinha.
    //
    // A assimetria também é deliberada — entra rápido (2 amostras, 10 s), sai
    // devagar (3 amostras, 15 s). Errar para "fundo parado" é invisível; errar
    // para "fundo disputando com o jogo" é o problema que isto resolve.
    readonly property int  entraEm: 70
    readonly property int  saiEm:   55
    property int  acimaSeguidas: 0
    property int  abaixoSeguidas: 0
    property bool gpuOcupada: false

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
                    root.avaliarCarga();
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

    function avaliarCarga() {
        if (root.gpuUsage >= root.entraEm) {
            root.abaixoSeguidas = 0;
            root.acimaSeguidas += 1;
            if (root.acimaSeguidas >= 2) root.gpuOcupada = true;
        } else if (root.gpuUsage < root.saiEm) {
            root.acimaSeguidas = 0;
            root.abaixoSeguidas += 1;
            if (root.abaixoSeguidas >= 3) root.gpuOcupada = false;
        } else {
            // Zona morta entre 55 e 70: nenhum contador avança. É ela que
            // impede a oscilação — uma leitura no meio não muda de estado nem
            // reinicia a contagem do estado atual.
            root.acimaSeguidas = 0;
            root.abaixoSeguidas = 0;
        }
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
}
