pragma Singleton

// Dono do perfil de áudio: qual preset vale para qual saída, e o volume-alvo
// de cada uma.
//
// POR QUE É SINGLETON
// A `Bar` vive dentro de `Variants { model: Quickshell.screens }`, uma por
// monitor, e o `AudioPanel` vive dentro dela. Se a reação a
// `defaultAudioSinkChanged` morasse no painel, dois monitores disparariam
// **dois** `rice-eq load` e duas escritas de volume na mesma troca, em corrida.
// Aqui acontece uma vez.

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    readonly property string caminho: Quickshell.env("HOME") + "/.config/rice/audio.json"
    property var mapa: null
    property string presetAtual: "?"
    property var presets: []

    readonly property var sink: Pipewire.defaultAudioSink
    // Sem tracking o `node.name` não é populado, e é por ele que o mapa é
    // chaveado — o `id` do PipeWire muda a cada replug.
    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }

    readonly property string sinkNome: root.sink ? (root.sink.name || "") : ""
    readonly property var perfil: {
        if (!root.mapa || !root.sinkNome) return null;
        return (root.mapa.dispositivos || {})[root.sinkNome] || null;
    }
    readonly property string rotulo: root.perfil ? root.perfil.rotulo
                                                 : (root.sink ? root.sink.description : "")

    FileView {
        id: arquivo
        path: root.caminho
        watchChanges: true
        printErrors: false
        // Escrita atômica: o `marcarReferencia` reescreve o arquivo inteiro, e
        // um JSON meio gravado seria lido como mapa inválido na próxima carga.
        atomicWrites: true
        onFileChanged: reload()
        onLoaded: {
            try { root.mapa = JSON.parse(text()); }
            catch (e) { root.mapa = null; }
        }
        onLoadFailed: root.mapa = null
    }

    // ── processos ───────────────────────────────────────────────────────────
    property string alvoPreset: ""
    Process {
        id: carregar
        command: [Quickshell.env("HOME") + "/.rice/bin/rice-eq", "load", root.alvoPreset]
        onExited: root.consultar()
    }
    Process {
        id: consultarProc
        command: [Quickshell.env("HOME") + "/.rice/bin/rice-eq", "current"]
        stdout: StdioCollector { onStreamFinished: root.presetAtual = text.trim() }
    }
    Process {
        id: listarProc
        command: [Quickshell.env("HOME") + "/.rice/bin/rice-eq", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.presets = text.trim().split("\n").filter(l => l.length)
        }
    }
    Process {
        id: bypassProc
        command: [Quickshell.env("HOME") + "/.rice/bin/rice-eq", "bypass"]
    }

    function aplicar(nome) {
        if (!nome) return;
        root.alvoPreset = nome;
        carregar.running = true;
    }
    function consultar() { consultarProc.running = true; }
    function listar()    { listarProc.running = true; }
    function alternarBypass() { bypassProc.running = true; }

    // ── troca de saída ──────────────────────────────────────────────────────
    // O volume não é escrito no mesmo instante do evento: o WirePlumber
    // restaura o volume lembrado do dispositivo logo depois de ele virar
    // padrão, e escrever junto vira corrida — às vezes a nossa escrita vence,
    // às vezes a dele. Um quarto de segundo depois, a última palavra é sempre
    // a nossa.
    Timer {
        id: assentar
        interval: 250
        onTriggered: {
            if (!root.perfil) return;
            if (root.perfil.volumeAlvo !== undefined && root.sink && root.sink.audio)
                root.sink.audio.volume = root.perfil.volumeAlvo;
        }
    }

    onSinkNomeChanged: {
        if (!root.sinkNome) return;
        const preset = root.perfil ? root.perfil.preset
                                   : (root.mapa ? root.mapa.presetPadrao : "");
        // Saída desconhecida cai no padrão em vez de manter o preset da
        // anterior — trocar para o monitor com o EQ do fone ligado soa pior
        // que não equalizar nada.
        root.aplicar(preset);
        assentar.restart();
    }

    // ── controle externo ────────────────────────────────────────────────────
    // Serve a atalho de teclado, a script e — o motivo prático mais imediato —
    // à bancada de captura, que precisa abrir o painel numa aba específica
    // para fotografá-lo.
    //
    // O sinal existe porque o painel vive dentro da barra, e a barra é
    // instanciada uma por monitor: o singleton não tem uma instância de painel
    // para chamar, então anuncia e quem estiver montado responde.
    signal pedirAbertura(string aba)

    IpcHandler {
        target: "audio"

        function abrir(aba: string): void { root.pedirAbertura(aba || "saida"); }
        function preset(nome: string): void { root.aplicar(nome); }
        function bypass(): void { root.alternarBypass(); }
        function referencia(): void { root.marcarReferencia(); }
        function estado(): string {
            return root.rotulo + " · preset " + root.presetAtual;
        }
    }

    Component.onCompleted: { root.listar(); root.consultar(); }

    // Marca o nível atual como referência daquela saída. Normalizar volume por
    // fórmula exigiria os dB reais de cada caminho, que não temos; calibrar uma
    // vez por ouvido e gravar resolve o salto de 40% no HDMI contra 80% no
    // dongle.
    function marcarReferencia() {
        if (!root.mapa || !root.sinkNome || !root.sink || !root.sink.audio) return;
        const d = root.mapa.dispositivos || {};
        if (!d[root.sinkNome])
            d[root.sinkNome] = { rotulo: root.sink.description || root.sinkNome,
                                 preset: root.mapa.presetPadrao };
        d[root.sinkNome].volumeAlvo = root.sink.audio.volume;
        root.mapa.dispositivos = d;
        arquivo.setText(JSON.stringify(root.mapa, null, 2) + "\n");
    }
}
