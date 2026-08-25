// Restaura janelas recolhidas quando elas ganham foco.
//
// Recolher manda a janela para uma gaveta (workspace especial). Clicar nela no
// dock, ou na barra de janelas, so' a FOCA — e focar uma janela que vive numa
// gaveta faz o Hyprland revelar a gaveta: a janela aparece sobreposta e some
// de novo assim que o foco sai. Isso e' espiar, nao restaurar.
//
// Este observador fecha o ciclo: quando uma janela QUE NOS RECOLHEMOS ganha
// foco, ele chama o `rice-restore`, que a devolve ao workspace de origem,
// fecha a gaveta e deixa o foco nela.
//
// ── por que consultar o registro em vez do nome do workspace ─────────────────
// Testar "o workspace comeca com special:" pegaria tambem a gaveta de rascunho
// do Super+crase, que o usuario abre de proposito e nao quer ver esvaziada. O
// registro em ~/.cache/rice-minimizadas lista exatamente as janelas que o botao
// de recolher mandou para la'. Fora dessa lista, este arquivo nao age.

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

Scope {
    id: root

    readonly property string registro:
        (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
        + "/rice-minimizadas"

    // ENDERECO SEM PREFIXO.
    //
    // O `hyprctl` devolve "0x55e82a894030"; o Quickshell devolve o mesmo
    // ponteiro como "55e82a894030", sem o 0x. Comparar os dois direto nunca
    // casa, e o efeito e' este arquivo parecer morto — nenhum erro, nenhuma
    // acao. Custou uma sessao de depuracao. Tudo aqui e' normalizado sem
    // prefixo, e o 0x volta so' na hora de chamar o script.
    function semPrefixo(a) {
        if (!a) return "";
        return a.indexOf("0x") === 0 ? a.substring(2) : a;
    }

    // Enderecos recolhidos por nos. O `rice-minimize` escreve, este lado le.
    property var recolhidas: ({})

    FileView {
        path: root.registro
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const mapa = {};
            for (const linha of text().split("\n")) {
                const campos = linha.split("\t");
                if (campos.length >= 2 && campos[0].length > 0)
                    mapa[root.semPrefixo(campos[0])] = true;
            }
            root.recolhidas = mapa;
        }
        // Arquivo ainda nao existe: nenhuma janela foi recolhida nesta sessao.
        onLoadFailed: root.recolhidas = ({})
    }

    Process { id: restaurador }

    // Guarda contra reentrada: o proprio `rice-restore` da foco a janela, o que
    // dispara este mesmo sinal de novo. Sem isto sao duas chamadas por clique.
    property string emCurso: ""

    Timer {
        id: destrava
        interval: 900
        onTriggered: root.emCurso = ""
    }

    Connections {
        target: Hyprland

        function onActiveToplevelChanged() {
            const tl = Hyprland.activeToplevel;
            if (!tl || !tl.address) return;

            const chave = root.semPrefixo(tl.address);
            if (root.emCurso === chave) return;
            if (!root.recolhidas[chave]) return;

            root.emCurso = chave;
            destrava.restart();

            restaurador.command = [Quickshell.env("HOME") + "/.rice/bin/rice-restore",
                                   "0x" + chave];
            restaurador.running = true;
        }
    }
}
