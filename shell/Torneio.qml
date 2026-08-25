pragma Singleton

// Dono do estado do torneio de IAs.
//
// POR QUE É SINGLETON
// A `Bar` vive dentro de `Variants { model: Quickshell.screens }`, uma por
// monitor. Se a leitura do estado morasse no painel, dois monitores rodariam
// dois `rice-torneio estado` a cada intervalo — e, pior, os dois disparariam
// `copiar` no mesmo clique, deixando o clipboard num estado que depende de qual
// processo terminou por último. Aqui acontece uma vez.

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string bin: Quickshell.env("HOME") + "/.rice/bin/rice-torneio"

    property var estado: null
    property var tese: null
    property string ultimoErro: ""

    readonly property bool ativo:      root.estado ? (root.estado.ativo === true) : false
    readonly property string ident:    root.ativo ? (root.estado.ident || "") : ""
    readonly property string fase:     root.ativo ? (root.estado.fase || "") : ""
    readonly property string nivel:    root.ativo ? (root.estado.nivel || "") : ""
    readonly property var aguardando:  root.ativo ? (root.estado.aguardando || []) : []
    readonly property var janelas:     root.ativo ? (root.estado.janelas || ({})) : ({})
    readonly property bool esperando:  root.aguardando.length > 0
    readonly property bool temAbas:    Object.keys(root.janelas).length > 0

    // Vermelho é o único nível que impede: o briefing não sai da máquina, então
    // não há aba para abrir nem prompt para colar.
    readonly property bool vermelho: root.nivel === "VERMELHO"

    // As decisões vêm do mesmo `thesis.json` que alimenta o módulo da tese —
    // são as 117 abertas, com id, prioridade e há quantos dias estão paradas.
    // Reaproveitar o arquivo evita um segundo gerador dizendo outra coisa.
    readonly property var decisoes: root.tese ? (root.tese.decisoes.itens || []) : []

    signal pedirAbertura()

    // ── leitura ─────────────────────────────────────────────────────────────
    FileView {
        path: Quickshell.env("HOME") + "/.config/rice/thesis.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.tese = JSON.parse(text()); } catch (e) { root.tese = null; } }
        onLoadFailed: root.tese = null
    }

    Process {
        id: consulta
        command: [root.bin, "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.estado = JSON.parse(text); }
                catch (e) { root.estado = null; }
            }
        }
    }

    // Ritmo desigual de propósito. Enquanto o torneio espera você colar, o
    // painel precisa refletir a chegada de cada resposta quase na hora; parado,
    // um processo a cada dois segundos seria desperdício o dia inteiro.
    Timer {
        interval: root.esperando ? 2000 : 8000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!consulta.running) consulta.running = true
    }

    // ── ações ───────────────────────────────────────────────────────────────
    property var _fila: []
    Process {
        id: acao
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.ultimoErro = text.trim() }
        onExited: {
            root.atualizar();
            if (root._fila.length > 0) { const p = root._fila.shift(); acao.command = p; acao.running = true; }
        }
    }

    function _executar(args) {
        const cmd = [root.bin].concat(args);
        // Enfileirar em vez de descartar: dois cliques rápidos em "copiar" não
        // podem deixar o clipboard com o prompt do jurado errado.
        if (acao.running) { root._fila.push(cmd); return; }
        root.ultimoErro = "";
        acao.command = cmd;
        acao.running = true;
    }

    function atualizar()          { if (!consulta.running) consulta.running = true; }
    function copiar(jurado)       { root._executar(["copiar", jurado]); }
    // O vigia de tela NÃO entra na fila: ele não termina, e um processo que
    // não termina na fila do widget travaria todo clique seguinte. Quem o liga
    // é o próprio `janelas`, solto, do lado do Python.
    function abrirAbas()          { root._executar(["janelas"]); }
    function fecharAbas()         { root._executar(["fechar"]); }
    function cancelar()           { root._executar(["cancelar"]); }
    function abrir(ident, jurados, rounds) {
        root._executar(["abrir", ident, "--jurados", jurados.join(","),
                        "--rounds", String(rounds)]);
    }

    // Abertura por IPC, no mesmo idioma do painel de áudio.
    IpcHandler {
        target: "torneio"
        function abrir(): string { root.pedirAbertura(); return "ok"; }
        function copiar(jurado: string): string { root.copiar(jurado); return "ok"; }
        function estado(): string {
            return root.ativo ? (root.ident + " · " + root.fase) : "nenhum torneio ativo";
        }
    }
}
